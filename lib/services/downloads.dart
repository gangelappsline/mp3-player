import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/song.dart';
import 'catalog.dart';
import 'local_store.dart';

enum DownloadStatus { idle, downloading, saving, done, failed }

/// Estado de una descarga, para pintar el botón y la barra de progreso.
class DownloadState {
  const DownloadState({
    this.progress = 0,
    this.totalBytes = 0,
    this.receivedBytes = 0,
    this.status = DownloadStatus.idle,
    this.message,
    this.song,
  });

  /// 0–1; < 0 si el servidor no informa el tamaño total.
  final double progress;
  final int totalBytes;
  final int receivedBytes;
  final DownloadStatus status;

  /// Error legible (solo con [DownloadStatus.failed]).
  final String? message;

  /// Canción resultante (solo con [DownloadStatus.done]).
  final Song? song;

  bool get active =>
      status == DownloadStatus.downloading || status == DownloadStatus.saving;

  bool get finished =>
      status == DownloadStatus.done || status == DownloadStatus.failed;

  DownloadState copyWith({
    double? progress,
    int? totalBytes,
    int? receivedBytes,
    DownloadStatus? status,
    String? message,
    Song? song,
  }) =>
      DownloadState(
        progress: progress ?? this.progress,
        totalBytes: totalBytes ?? this.totalBytes,
        receivedBytes: receivedBytes ?? this.receivedBytes,
        status: status ?? this.status,
        message: message ?? this.message,
        song: song ?? this.song,
      );
}

/// Descarga audios del catálogo a la carpeta de música del teléfono.
///
/// Los archivos van a `<documentos de la app>/Audixa/<artista> - <título>.mp3`.
///
/// Se elige esa carpeta (y no `Música/`) porque desde Android 10 una app no
/// puede escribir en carpetas públicas sin SAF o MediaStore; la biblioteca de
/// Audixa **sí** muestra estos archivos: `DownloadsController` los guarda en
/// `library/downloaded_songs` y `LibraryController` los une a lo escaneado.
class LibraryDownloader {
  LibraryDownloader({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Nombre de archivo saneado (`/`, `:`, `"`… rompen MediaStore en algunos
  /// fabricantes) con la extensión real del audio.
  String fileNameFor(CatalogTrack track) =>
      '${_sanitize('${track.creator} - ${track.title}')}${_extension(track.url)}';

  /// Carpeta destino: documentos de la app (siempre escribible, sin permisos).
  Future<Directory> targetDirectory() async {
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final dir = Directory(p.join(base.path, 'Audixa'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// `true` si la pista ya está en la biblioteca (por URL o por título+artista).
  bool isInLibrary(List<Song> library, CatalogTrack track) =>
      findInLibrary(library, track) != null;

  /// Busca la canción de [track] en la biblioteca escaneada.
  ///
  /// El catálogo no guarda la ruta del archivo en la [Song], así que se compara
  /// por título y artista (ignorando mayúsculas y espacios sobrantes).
  Song? findInLibrary(List<Song> library, CatalogTrack track) {
    final title = _key(track.title);
    final artist = _key(track.creator);
    for (final song in library) {
      if (song.uri == track.url) return song;
      if (_key(song.title) == title && _key(song.artist) == artist) return song;
    }
    return null;
  }

  /// Descarga [track]. Nunca lanza: devuelve el estado final.
  Future<DownloadState> download(
    CatalogTrack track, {
    void Function(DownloadState state)? onProgress,
  }) async {
    var state = const DownloadState(status: DownloadStatus.downloading);
    onProgress?.call(state);

    File? target;
    try {
      final dir = await targetDirectory();
      target = await _unusedName(File(p.join(dir.path, fileNameFor(track))));

      final response = await _client
          .send(http.Request('GET', Uri.parse(track.url)))
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) {
        throw const _DownloadError('el servidor respondió con un error');
      }

      final total = response.contentLength ?? 0;
      final sink = target.openWrite();
      var received = 0;

      try {
        await for (final chunk in response.stream.timeout(const Duration(seconds: 45))) {
          sink.add(chunk);
          received += chunk.length;
          state = state.copyWith(
            status: DownloadStatus.downloading,
            receivedBytes: received,
            totalBytes: total,
            progress: total > 0 ? (received / total).clamp(0.0, 1.0) : -1,
          );
          onProgress?.call(state);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }

      state = state.copyWith(status: DownloadStatus.saving, progress: 1);
      onProgress?.call(state);

      // La canción permite reproducir al instante aunque el escaneo tarde.
      final song = Song(
        id: target.path.hashCode & 0x7fffffff,
        title: track.title,
        artist: track.creator,
        album: track.album,
        uri: target.uri.toString(),
        durationMs: track.durationMs,
        dateAdded: DateTime.now().millisecondsSinceEpoch,
      );
      final done = DownloadState(
        status: DownloadStatus.done,
        progress: 1,
        totalBytes: total,
        receivedBytes: received,
        song: song,
      );
      onProgress?.call(done);
      return done;
    } on _DownloadError catch (error) {
      await _deleteQuietly(target);
      final failed = DownloadState(
        status: DownloadStatus.failed,
        message: 'No se pudo descargar: ${error.message}.',
      );
      onProgress?.call(failed);
      return failed;
    } catch (_) {
      // Cualquier fallo de red, disco o cancelación termina igual: se borra el
      // archivo a medias y se informa con un mensaje accionable.
      await _deleteQuietly(target);
      final failed = DownloadState(
        status: DownloadStatus.failed,
        message: 'No se pudo descargar el archivo. Revisa tu conexión.',
      );
      onProgress?.call(failed);
      return failed;
    }
  }

  Future<void> _deleteQuietly(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Si no se puede borrar, queda un archivo a medias que el usuario puede
      // eliminar; no se muestra otro error por eso.
    }
  }

  /// `nombre.mp3`, `nombre (2).mp3`… para nunca sobrescribir una descarga.
  Future<File> _unusedName(File file) async {
    if (!await file.exists()) return file;
    final dir = file.parent.path;
    final base = p.basenameWithoutExtension(file.path);
    final ext = p.extension(file.path);
    for (var i = 2; i < 1000; i++) {
      final candidate = File(p.join(dir, '$base ($i)$ext'));
      if (!await candidate.exists()) return candidate;
    }
    return file;
  }

  String _extension(String url) {
    final path = Uri.parse(url).path.toLowerCase();
    for (final ext in const ['.mp3', '.ogg', '.m4a']) {
      if (path.endsWith(ext)) return ext;
    }
    return '.mp3';
  }

  String _sanitize(String value) {
    final clean = value
        .replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return 'Audixa';
    return clean.length > 100 ? clean.substring(0, 100) : clean;
  }

  String _key(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Error interno con un mensaje corto para la UI.
class _DownloadError implements Exception {
  const _DownloadError(this.message);

  final String message;
}

final libraryDownloaderProvider =
    Provider<LibraryDownloader>((ref) => LibraryDownloader());

/// Descargas en curso, por id de pista del catálogo.
///
/// Viven en Riverpod (no en la pantalla) para que **sigan** si el usuario cambia
/// de pestaña o cierra la hoja de Descubrir.
class DownloadsController extends Notifier<Map<String, DownloadState>> {
  @override
  Map<String, DownloadState> build() => const {};

  /// Lanza la descarga de [track] y devuelve su estado final.
  Future<DownloadState> download(CatalogTrack track) async {
    final current = state[track.id];
    if (current != null && current.active) return current;

    final downloader = ref.read(libraryDownloaderProvider);
    final result = await downloader.download(
      track,
      onProgress: (next) => state = {...state, track.id: next},
    );
    _remember(track, result);
    return result;
  }

  /// Añade (o reemplaza) la canción descargada en el índice de la biblioteca.
  void _indexSong(Song song) {
    final store = ref.read(localStoreProvider);
    final songs = store.readDownloadedSongs();
    final updated = [
      song,
      for (final existing in songs)
        if (existing.title != song.title || existing.artist != song.artist) existing,
    ];
    unawaited(store.writeDownloadedSongs(updated));
  }

  /// Guarda el resultado en el historial persistente (para mostrarlo tras
  /// reiniciar) y lo más reciente queda primero.
  void _remember(CatalogTrack track, DownloadState result) {
    final song = result.song;
    if (result.status == DownloadStatus.done && song != null) _indexSong(song);

    final store = ref.read(localStoreProvider);
    final entries = store.readDownloads();
    final updated = <Map<dynamic, dynamic>>[
      {
        ...track.toJson(),
        'status': result.status.name,
        'at': DateTime.now().millisecondsSinceEpoch,
      },
      for (final entry in entries)
        if (entry['id'] != track.id) entry,
    ];
    unawaited(store.writeDownloads(updated.take(100).toList(growable: false)));
  }
}

final downloadsProvider =
    NotifierProvider<DownloadsController, Map<String, DownloadState>>(
  DownloadsController.new,
);
