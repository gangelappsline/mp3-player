import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../data/song.dart';
import '../../services/favorites.dart';
import '../../services/library.dart';
import '../../services/local_store.dart';
import '../../services/playlists.dart';
import '../../widgets/song_actions_sheet.dart';
import '../../widgets/song_tile.dart';
import '../player/player_provider.dart';

/// Favoritos + listas de reproducción locales.
class PlaylistsPage extends ConsumerWidget {
  const PlaylistsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final playlists = ref.watch(playlistsProvider);
    final favoriteIds = ref.watch(favoritesProvider);

    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.favorite_rounded)),
          title: Text(t.favorites),
          subtitle: Text('${favoriteIds.length} ${t.songs}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const _FavoritesSheet(),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(t.playlists,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        IconButton(
          tooltip: t.newPlaylist,
          onPressed: () => _createPlaylist(context, ref),
          icon: const Icon(Icons.add_circle_rounded, size: 30),
        ),
      ]),
      if (playlists.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Center(child: Text(t.playlistsEmpty)),
        ),
      // key por nombre: si se renombra o reordena, Flutter no confunde tarjetas.
      for (var index = 0; index < playlists.length; index++)
        _PlaylistCard(key: ValueKey(playlists[index].name), index: index, playlist: playlists[index]),
    ]);
  }

  Future<void> _createPlaylist(BuildContext context, WidgetRef ref) async {
    final t = AppStrings.of(context);
    final name = await askText(context, title: t.newPlaylist, label: t.playlistName);
    if (name == null || name.isEmpty) return;
    await ref.read(playlistsProvider.notifier).create(name);
  }
}

/// Tarjeta de una lista con menú de renombrar/eliminar.
class _PlaylistCard extends ConsumerWidget {
  const _PlaylistCard({super.key, required this.index, required this.playlist});

  final int index;
  final Playlist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final controller = ref.read(playlistsProvider.notifier);
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.queue_music_rounded)),
        title: Text(playlist.name),
        subtitle: Text('${playlist.songIds.length} ${t.songs}'),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _PlaylistSheet(index: index),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            if (action == 'rename') {
              final name = await askText(context, title: t.rename, label: t.playlistName, initial: playlist.name);
              if (name != null) await controller.rename(index, name);
            } else if (action == 'delete') {
              final confirmed = await _confirmDelete(context, t);
              if (confirmed) await controller.delete(index);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'rename', child: Text(t.rename)),
            PopupMenuItem(value: 'delete', child: Text(t.delete)),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context, AppStrings t) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.deletePlaylistTitle),
        content: Text(t.deletePlaylistBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.delete)),
        ],
      ),
    );
    return result ?? false;
  }
}

/// Contenido de una lista: pistas ordenables, quitar y añadir canciones.
class _PlaylistSheet extends ConsumerWidget {
  const _PlaylistSheet({required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final playlists = ref.watch(playlistsProvider);
    // La hoja puede seguir abierta si la lista se borra desde otro sitio.
    if (index >= playlists.length) {
      return SafeArea(child: Center(child: Text(t.playlistEmpty)));
    }
    final playlist = playlists[index];
    final controller = ref.read(playlistsProvider.notifier);
    final library = ref.watch(libraryProvider).songs;
    final songs = PlaylistsController.resolve(library, playlist);

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Column(children: [
          ListTile(
            title: Text(playlist.name, style: Theme.of(context).textTheme.titleLarge),
            trailing: IconButton(
              tooltip: t.addSongs,
              onPressed: () => _addSongs(context, ref, playlist),
              icon: const Icon(Icons.add),
            ),
          ),
          Expanded(
            child: songs.isEmpty
                ? Center(child: Text(t.playlistEmpty))
                : ReorderableListView.builder(
                    itemCount: songs.length,
                    onReorder: (oldIndex, newIndex) {
                      if (newIndex > oldIndex) newIndex--;
                      final ids = songs.map((s) => s.id).toList();
                      final moved = ids.removeAt(oldIndex);
                      ids.insert(newIndex, moved);
                      controller.reorder(index, ids);
                    },
                    itemBuilder: (context, i) => Dismissible(
                      key: ValueKey(songs[i].id),
                      onDismissed: (_) => controller.removeSong(index, songs[i].id),
                      child: SongTile(
                        song: songs[i],
                        onTap: () => ref.read(playerProvider.notifier).playQueue(songs, startIndex: i),
                        onLongPress: () => showSongActions(
                          context,
                          ref,
                          songs[i],
                          onPlay: () => ref
                              .read(playerProvider.notifier)
                              .playQueue(songs, startIndex: i),
                        ),
                      ),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }

  Future<void> _addSongs(BuildContext context, WidgetRef ref, Playlist playlist) async {
    final t = AppStrings.of(context);
    final library = ref.read(libraryProvider).songs;
    final selected = {...playlist.songIds};

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .75,
            child: Column(children: [
              ListTile(
                title: Text(t.addSongs),
                trailing: TextButton(
                  onPressed: () async {
                    await ref.read(playlistsProvider.notifier).addSongs(index, selected);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(t.save),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: library.length,
                  itemBuilder: (context, i) {
                    final song = library[i];
                    return CheckboxListTile(
                      value: selected.contains(song.id),
                      title: Text(song.title),
                      subtitle: Text(song.artist),
                      onChanged: (checked) => setSheetState(() {
                        if (checked == true) {
                          selected.add(song.id);
                        } else {
                          selected.remove(song.id);
                        }
                      }),
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FavoritesSheet extends ConsumerWidget {
  const _FavoritesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final library = ref.watch(libraryProvider).songs;
    final favoriteIds = ref.watch(favoritesProvider);
    final songs = library.where((s) => favoriteIds.contains(s.id)).toList(growable: false);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(children: [
          ListTile(title: Text(t.favorites, style: Theme.of(context).textTheme.titleLarge)),
          Expanded(
            child: songs.isEmpty
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t.noFavorites, textAlign: TextAlign.center)))
                : ListView.builder(
                    itemCount: songs.length,
                    itemBuilder: (context, index) => SongTile(
                      song: songs[index],
                      onTap: () => ref.read(playerProvider.notifier).playQueue(songs, startIndex: index),
                      onLongPress: () => showSongActions(
                        context,
                        ref,
                        songs[index],
                        onPlay: () => ref
                            .read(playerProvider.notifier)
                            .playQueue(songs, startIndex: index),
                      ),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Diálogo de texto reutilizable (crear / renombrar).
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final t = AppStrings.of(context);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(t.save),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}
