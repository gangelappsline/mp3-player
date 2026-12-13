import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// Un audio encontrado en un catálogo abierto, listo para descargar.
class CatalogTrack {
  const CatalogTrack({
    required this.id,
    required this.title,
    this.creator = 'Desconocido',
    this.album = 'Internet Archive',
    this.license = 'Desconocida',
    this.durationMs = 0,
    this.url = '',
    this.pageUrl = '',
  });

  /// Identificador interno con prefijo del servidor (`ia:…`).
  final String id;
  final String title;
  final String creator;
  final String album;

  /// Licencia tal como la informa el catálogo (CC BY, Dominio público, …).
  final String license;
  final int durationMs;

  /// URL directa del audio (MP3/OGG) para descargar y reproducir.
  final String url;

  /// Página del elemento en el catálogo, para revisar la licencia completa.
  final String pageUrl;

  Duration get duration => Duration(milliseconds: durationMs);

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'creator': creator,
        'album': album,
        'license': license,
        'durationMs': durationMs,
        'url': url,
        'pageUrl': pageUrl,
      };

  factory CatalogTrack.fromJson(Map<dynamic, dynamic> json) => CatalogTrack(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Sin título',
        creator: json['creator'] as String? ?? 'Desconocido',
        album: json['album'] as String? ?? 'Internet Archive',
        license: json['license'] as String? ?? 'Desconocida',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        url: json['url'] as String? ?? '',
        pageUrl: json['pageUrl'] as String? ?? '',
      );
}

/// Error de catálogo con un mensaje ya listo para mostrarse al usuario.
class CatalogException implements Exception {
  const CatalogException(this.message);

  final String message;

  @override
  String toString() => 'CatalogException: $message';
}

/// Busca audios con licencia libre en Internet Archive.
///
/// Solo se usa la **API pública de metadatos** (`advancedsearch.php` y
/// `metadata/`), que no requiere clave.
///
/// ¿Por qué no YouTube o Spotify? Descargar su audio incumple sus términos de
/// servicio y, en México, la Ley Federal del Derecho de Autor: una copia privada
/// no cubre obtener el archivo saltándose la plataforma. Este catálogo solo
/// ofrece obras con licencia Creative Commons o de dominio público.
class ArchiveCatalog {
  ArchiveCatalog({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Colecciones con música de dominio público o licencias Creative Commons.
  static const collections = <String>[
    'netlabels', // sellos que publican bajo CC
    'audio_music', // música de la comunidad
    'opensource_audio', // audio abierto
  ];

  /// Busca [query] y devuelve hasta [limit] pistas con audio reproducible.
  ///
  /// La búsqueda no devuelve la URL de cada archivo: hay que pedir los metadatos
  /// de cada elemento, por eso se limita el número de resultados.
  Future<List<CatalogTrack>> search(String query, {int limit = 12}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': '($trimmed) AND mediatype:(audio) AND collection:(${collections.join(' OR ')})',
      'fl[]': const ['identifier', 'title', 'creator'],
      'rows': '$limit',
      'page': '1',
      'output': 'json',
    });

    final docs = await _searchDocs(uri);
    if (docs.isEmpty) return const [];

    // Se piden los metadatos en paralelo; cada elemento roto se descarta.
    final tracks = await Future.wait(docs.map(_trackFromDoc));
    final seen = <String>{};
    return tracks
        .whereType<CatalogTrack>()
        .where((track) => seen.add(track.id))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> _searchDocs(Uri uri) async {
    final body = await _getJson(uri);
    final response = body['response'];
    if (response is! Map) return const [];
    final docs = response['docs'];
    if (docs is! List) return const [];
    final result = <Map<String, dynamic>>[];
    for (final doc in docs) {
      if (doc is Map) result.add(doc.cast<String, dynamic>());
    }
    return result;
  }

  /// Metadatos de un elemento → pista descargable (la mejor pista de audio).
  Future<CatalogTrack?> _trackFromDoc(Map<String, dynamic> doc) async {
    final identifier = doc['identifier'] as String?;
    if (identifier == null || identifier.isEmpty) return null;

    try {
      final body = await _getJson(Uri.parse('https://archive.org/metadata/$identifier'));
      final files = body['files'];
      if (files is! List) return null;

      final audio = <Map<String, dynamic>>[];
      for (final file in files) {
        if (file is! Map) continue;
        final map = file.cast<String, dynamic>();
        if (isPlayableFile(map['name'], map['format'])) audio.add(map);
      }
      if (audio.isEmpty) return null;

      // Primero MP3 (lo reproduce cualquier Android) y, entre iguales, el
      // nombre más corto: los derivados añaden sufijos raros.
      audio.sort((a, b) {
        final mp3a = isMp3File(a['name'], a['format']) ? 0 : 1;
        final mp3b = isMp3File(b['name'], b['format']) ? 0 : 1;
        if (mp3a != mp3b) return mp3a - mp3b;
        return (a['name'] as String).length - (b['name'] as String).length;
      });
      final file = audio.first;
      final name = file['name'] as String;

      final metadata = body['metadata'] is Map ? body['metadata'] as Map : const <String, dynamic>{};

      return CatalogTrack(
        id: 'ia:$identifier',
        title: firstText(doc['title'] ?? metadata['title']) ?? identifier,
        creator: firstText(doc['creator'] ?? metadata['creator']) ?? 'Desconocido',
        album: firstText(metadata['album']) ?? 'Internet Archive',
        license: normalizeLicense(metadata, identifier),
        durationMs: durationMsOf(file['length']),
        url: 'https://archive.org/download/$identifier/${Uri.encodeComponent(name)}',
        pageUrl: 'https://archive.org/details/$identifier',
      );
    } on CatalogException {
      // Un elemento con metadatos rotos no debe tumbar toda la búsqueda.
      return null;
    }
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
    } on Exception {
      throw const CatalogException(
        'No se pudo conectar al catálogo. Revisa tu conexión a internet.',
      );
    }
    if (response.statusCode != 200) {
      throw CatalogException(
        'El catálogo respondió ${response.statusCode}. Inténtalo más tarde.',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const CatalogException('El catálogo devolvió una respuesta inesperada.');
      }
      return decoded.cast<String, dynamic>();
    } on FormatException {
      throw const CatalogException('El catálogo devolvió una respuesta inesperada.');
    }
  }
}

// --- Utilidades de parseo (públicas para poder probarlas) -------------------

/// Internet Archive devuelve `title`/`creator` como texto **o como lista**.
String? firstText(Object? value) {
  if (value == null) return null;
  if (value is List) {
    for (final item in value) {
      final text = firstText(item);
      if (text != null) return text;
    }
    return null;
  }
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

/// ¿El archivo de metadatos es un audio reproducible en Android?
bool isPlayableFile(Object? name, Object? format) {
  final n = (name as String? ?? '').toLowerCase();
  final f = (format as String? ?? '').toLowerCase();
  final hasAudioFormat = f.contains('mp3') || f.contains('ogg') || f.contains('audio');
  final hasAudioSuffix = n.endsWith('.mp3') || n.endsWith('.ogg') || n.endsWith('.m4a');
  return hasAudioFormat && hasAudioSuffix;
}

/// ¿Es un MP3? Se prefiere porque cualquier Android lo reproduce sin códecs.
bool isMp3File(Object? name, Object? format) =>
    (name as String? ?? '').toLowerCase().endsWith('.mp3') ||
    (format as String? ?? '').toLowerCase().contains('mp3');

/// El campo `length` viene como "243.51" o "03:12" (a veces con un sufijo `€`).
int durationMsOf(Object? value) {
  if (value == null) return 0;
  if (value is num) return (value * 1000).round();
  final text = value.toString().split('€').first.trim();
  if (text.isEmpty) return 0;
  final seconds = double.tryParse(text);
  if (seconds != null) return (seconds * 1000).round();
  final parts = text.split(':');
  if (parts.length < 2 || parts.length > 3) return 0;
  var total = 0.0;
  for (final part in parts) {
    final parsed = double.tryParse(part);
    if (parsed == null) return 0;
    total = total * 60 + parsed;
  }
  return (total * 1000).round();
}

/// Convierte la licencia de los metadatos en un texto corto y legible.
String normalizeLicense(Map metadata, String identifier) {
  final value = firstText(metadata['licenseurl'] ?? metadata['license'] ?? metadata['rights']);
  if (value == null || value.isEmpty) {
    // Los sellos de «netlabels» publican casi siempre bajo Creative Commons.
    return identifier.startsWith('netlabels') ? 'Creative Commons' : 'Dominio público / CC';
  }
  return value
      .replaceFirst('https://', '')
      .replaceFirst('http://', '')
      .replaceFirst('creativecommons.org/licenses/', 'CC ')
      .replaceFirst('creativecommons.org/publicdomain/', 'Dominio público ')
      .replaceAll(RegExp(r'/+$'), '');
}

final archiveCatalogProvider = Provider<ArchiveCatalog>((ref) => ArchiveCatalog());
