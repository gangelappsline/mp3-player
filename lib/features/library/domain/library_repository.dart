import 'song.dart';

abstract interface class LibraryRepository {
  Future<bool> hasAudioPermission();
  Future<bool> requestAudioPermission();
  Future<List<Song>> scan({bool force = false});
  Future<List<Song>> getCachedSongs();
}
