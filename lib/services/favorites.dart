import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

/// Ids de las canciones marcadas con el corazón.
///
/// Es un provider compartido: el botón de favorito (Now Playing) y la lista de
/// favoritos leen el mismo estado, por eso se refrescan los dos al instante.
class FavoritesController extends Notifier<Set<int>> {
  @override
  Set<int> build() => ref.read(localStoreProvider).readFavoriteIds();

  Future<void> toggle(int songId) async {
    final next = {...state};
    if (!next.remove(songId)) next.add(songId);
    state = next;
    await ref.read(localStoreProvider).writeFavoriteIds(next);
  }

  bool contains(int songId) => state.contains(songId);
}

final favoritesProvider =
    NotifierProvider<FavoritesController, Set<int>>(FavoritesController.new);
