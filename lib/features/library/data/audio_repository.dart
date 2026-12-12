import 'package:hive_ce/hive.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../domain/library_repository.dart';
import '../domain/song.dart';

/// Adaptador del MediaStore de Android. En Android 13+ se usa READ_MEDIA_AUDIO;
/// Android 12L y anteriores usan READ_EXTERNAL_STORAGE mediante el plugin.
class AudioRepository implements LibraryRepository {
  AudioRepository({OnAudioQuery? query}) : _query = query ?? OnAudioQuery();

  final OnAudioQuery _query;
  Box<dynamic> get _cache => Hive.box<dynamic>('library_cache');

  @override
  Future<bool> hasAudioPermission() async {
    final status = await Permission.audio.status;
    if (status.isGranted) return true;
    // Compatibility fallback gestionado por permission_handler en Android <= 12.
    return (await Permission.storage.status).isGranted;
  }

  @override
  Future<bool> requestAudioPermission() async {
    final status = await Permission.audio.request();
    final granted = status.isGranted || (await Permission.storage.request()).isGranted;
    // Las notificaciones no bloquean el escaneo ni la reproducción en primer plano.
    if (granted) await Permission.notification.request();
    return granted;
  }

  @override
  Future<List<Song>> getCachedSongs() async {
    final raw = _cache.get('songs');
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) => Song.fromJson(item))
        .where((song) => song.uri.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<List<Song>> scan({bool force = false}) async {
    if (!await hasAudioPermission()) {
      throw const LibraryException('audio_permission_required');
    }
    // MediaStore mantiene el índice incremental del sistema; consultarlo en cada
    // apertura descubre altas/bajas sin volver a recorrer bytes de archivos.
    final media = await _query.querySongs(
      sortType: SongSortType.DATE_ADDED,
      orderType: OrderType.DESC_OR_GREATER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );
    final songs = media
        .where((item) => (item.data).isNotEmpty && (item.duration ?? 0) > 0)
        .map((item) => Song(
              id: item.id,
              title: item.title.trim().isEmpty ? 'Sin título' : item.title,
              uri: item.uri ?? item.data,
              artist: item.artist?.trim().isNotEmpty == true
                  ? item.artist!
                  : 'Desconocido',
              album: item.album ?? 'Desconocido',
              durationMs: item.duration ?? 0,
              track: item.track ?? 0,
              year: item.year,
              dateAdded: item.dateAdded ?? 0,
            ))
        .toList(growable: false);
    await _cache.put('songs', songs.map((song) => song.toJson()).toList());
    await _cache.put('last_scan', DateTime.now().millisecondsSinceEpoch);
    return songs;
  }
}

class LibraryException implements Exception {
  const LibraryException(this.code);
  final String code;
  @override
  String toString() => code;
}
