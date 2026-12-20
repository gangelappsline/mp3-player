import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/song.dart';
import 'local_store.dart';

/// Clave estable de la carátula de una canción: título + artista en minúsculas.
String coverKeyOf(Song song) =>
    '${song.title.toLowerCase().trim()}|${song.artist.toLowerCase().trim()}';

/// Descarga la carátula de cada canción desde Internet Archive, la misma fuente
/// con licencia abierta que usa la pestaña «Descubrir».
///
/// Para una canción se busca un elemento de audio cuyo título (y artista)
/// coincidan y se baja su imagen (`archive.org/services/img/<identificador>`).
/// El archivo queda en `<documentos de la app>/Audixa/covers/` y su ruta se
/// guarda en Hive (`library/covers`): cada carátula se descarga una sola vez y
/// las que no existen se recuerdan como «sin carátula» para no reintentarlas.
///
/// Cualquier fallo (sin red, sin coincidencia, imagen rota) devuelve `null` y la
/// UI sigue mostrando el icono de nota musical: una carátula nunca rompe la app.
class CoverService {
  CoverService(
    this._store, {
    http.Client? client,
    Future<Directory> Function()? directory,
  })  : _client = client ?? http.Client(),
        _directory = directory ?? _defaultDirectory;

  final LocalStore _store;
  final http.Client _client;
  final Future<Directory> Function() _directory;

  /// Peticiones en curso por clave: si dos widgets piden la misma carátula a la
  /// vez, se comparte una sola descarga.
  final Map<String, Future<File?>> _inFlight = {};

  /// Carpeta por defecto: documentos de la app (siempre escribible, sin permisos).
  static Future<Directory> _defaultDirectory() async {
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final dir = Directory(p.join(base.path, 'Audixa', 'covers'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Carátula de [song] en disco; la descarga si aún no está. `null` si no hay.
  Future<File?> coverFor(Song song) {
    final key = coverKeyOf(song);
    final cached = _store.readCoverPath(key);
    if (cached != null) {
      // `''` = ya se buscó y no había carátula: no se reintenta.
      if (cached.isEmpty) return Future.value(null);
      final file = File(cached);
      if (file.existsSync()) return Future.value(file);
    }
    return _inFlight.putIfAbsent(key, () => _fetch(song, key));
  }

  Future<File?> _fetch(Song song, String key) async {
    try {
      final identifier = await _findIdentifier(song);
      if (identifier == null) {
        // Sin coincidencia: se recuerda para no machacar la red en cada lista.
        await _store.writeCoverPath(key, '');
        return null;
      }
      final file = await _downloadImage(identifier, key);
      if (file != null) await _store.writeCoverPath(key, file.path);
      return file;
    } catch (_) {
      // Error de red/disco: no se cachea nada, se reintenta más tarde.
      return null;
    } finally {
      _inFlight.remove(key);
    }
  }

  /// Busca en Internet Archive el elemento de audio que coincide con la canción:
  /// primero por título + artista y, si no hay, solo por título.
  Future<String?> _findIdentifier(Song song) async {
    final title = _escape(song.title);
    final artist = _escape(song.artist);
    if (title.isEmpty) return null;

    final candidates = <String>[
      if (artist.isNotEmpty)
        'title:("$title") AND creator:("$artist") AND mediatype:(audio)',
      'title:("$title") AND mediatype:(audio)',
    ];
    for (final query in candidates) {
      final identifier = await _search(query);
      if (identifier != null) return identifier;
    }
    return null;
  }

  /// `advancedsearch.php` de archive.org: devuelve el primer identificador.
  ///
  /// Solo un 200 con lista de resultados cuenta como respuesta definitiva (vacía
  /// = «sin carátula», que se cachea); cualquier otro fallo lanza para que
  /// `_fetch` lo trate como transitorio y se reintente más tarde.
  Future<String?> _search(String query) async {
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': query,
      'fl[]': const ['identifier'],
      'rows': '5',
      'page': '1',
      'output': 'json',
    });
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw StateError('archive.org respondió ${response.statusCode}');
    }
    final Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw StateError('archive.org devolvió algo que no es JSON');
    }
    if (body is! Map) throw StateError('respuesta inesperada del catálogo');
    final responseNode = body['response'];
    if (responseNode is! Map) throw StateError('respuesta inesperada del catálogo');
    final docs = responseNode['docs'];
    if (docs is! List) throw StateError('respuesta inesperada del catálogo');
    for (final doc in docs) {
      final identifier = doc is Map ? doc['identifier'] : null;
      if (identifier is String && identifier.isNotEmpty) return identifier;
    }
    return null;
  }

  /// Baja la imagen del elemento y la guarda como `<clave>.jpg`.
  Future<File?> _downloadImage(String identifier, String key) async {
    final response = await _client
        .get(Uri.parse('https://archive.org/services/img/$identifier'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) return null;
    final bytes = response.bodyBytes;
    // Respuestas vacías o diminutas (errores disfrazados de 200) se descartan.
    if (bytes.length < 512) return null;
    final dir = await _directory();
    final file = File(p.join(dir.path, '${_fileName(key)}.jpg'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Quita las comillas del texto para poder usarlo dentro de la query.
  static String _escape(String value) =>
      value.replaceAll('"', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Nombre de archivo seguro para una clave de carátula.
  static String _fileName(String key) {
    final clean = key.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_').trim();
    if (clean.isEmpty) return 'cover';
    return clean.length > 80 ? clean.substring(0, 80) : clean;
  }
}

final coverServiceProvider = Provider<CoverService>(
  (ref) => CoverService(ref.read(localStoreProvider)),
);

/// Carátula de una canción: el archivo descargado o `null` (icono por defecto).
///
/// La familia usa la propia [Song] como clave, así cada fila pide solo su
/// carátula; las ya bajadas se leen de disco sin tocar la red.
final songCoverProvider = FutureProvider.family<File?, Song>(
  (ref, song) => ref.read(coverServiceProvider).coverFor(song),
);
