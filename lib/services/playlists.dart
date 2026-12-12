import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/song.dart';
import 'local_store.dart';

/// Listas de reproducción locales (crear, renombrar, borrar y editar pistas).
class PlaylistsController extends Notifier<List<Playlist>> {
  @override
  List<Playlist> build() => ref.read(localStoreProvider).readPlaylists();

  Future<void> _save(List<Playlist> playlists) async {
    state = playlists;
    await ref.read(localStoreProvider).writePlaylists(playlists);
  }

  /// Crea una lista. El nombre se recorta y los vacíos se ignoran.
  Future<void> create(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    await _save([...state, Playlist(name: clean)]);
  }

  Future<void> rename(int index, String name) async {
    final clean = name.trim();
    if (clean.isEmpty || index < 0 || index >= state.length) return;
    await _save([...state]..[index] = state[index].copyWith(name: clean));
  }

  Future<void> delete(int index) async {
    if (index < 0 || index >= state.length) return;
    await _save([...state]..removeAt(index));
  }

  Future<void> setSongs(int index, List<int> songIds) async {
    if (index < 0 || index >= state.length) return;
    await _save([...state]..[index] = state[index].copyWith(songIds: songIds));
  }

  Future<void> addSongs(int index, Set<int> songIds) async {
    if (index < 0 || index >= state.length) return;
    final merged = {...state[index].songIds, ...songIds}.toList();
    await setSongs(index, merged);
  }

  Future<void> removeSong(int index, int songId) async {
    if (index < 0 || index >= state.length) return;
    await setSongs(index, state[index].songIds.where((id) => id != songId).toList());
  }

  Future<void> reorder(int index, List<int> songIds) => setSongs(index, songIds);

  /// Convierte los ids guardados en canciones reales, respetando su orden y
  /// descartando las que ya no existen en la biblioteca.
  static List<Song> resolve(List<Song> library, Playlist playlist) {
    final byId = {for (final song in library) song.id: song};
    return [
      for (final id in playlist.songIds)
        if (byId[id] != null) byId[id]!,
    ];
  }
}

final playlistsProvider =
    NotifierProvider<PlaylistsController, List<Playlist>>(PlaylistsController.new);
