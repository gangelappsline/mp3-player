import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/song.dart';
import '../services/favorites.dart';
import '../services/local_store.dart';
import '../services/playlists.dart';
import '../features/player/player_provider.dart';

/// Muestra las acciones de una canción (mantener pulsada una fila).
///
/// [onPlay] permite que cada pantalla decida qué significa "Reproducir" (por
/// ejemplo, arrancar la cola con el contexto de su lista). Sin él, la canción
/// se reproduce sola.
Future<void> showSongActions(
  BuildContext context,
  WidgetRef ref,
  Song song, {
  VoidCallback? onPlay,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _SongActionsSheet(song: song, onPlay: onPlay),
  );
}

class _SongActionsSheet extends ConsumerWidget {
  const _SongActionsSheet({required this.song, this.onPlay});

  final Song song;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    final isFavorite = ref.watch(favoritesProvider).contains(song.id);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Encabezado con la canción que se está manipulando.
          ListTile(
            leading: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.music_note_rounded, color: colors.primary),
            ),
            title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${song.artist} · ${formatDuration(song.durationMs)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Divider(height: 1),
          _Action(
            icon: Icons.play_arrow_rounded,
            label: t.playNow,
            onTap: () {
              Navigator.of(context).pop();
              if (onPlay != null) {
                onPlay!();
              } else {
                ref.read(playerProvider.notifier).playQueue([song]);
              }
            },
          ),
          _Action(
            icon: Icons.queue_music_rounded,
            label: t.addToQueue,
            onTap: () async {
              Navigator.of(context).pop();
              final wasEmpty = !ref.read(playerProvider).hasQueue;
              await ref.read(playerProvider.notifier).enqueue(song);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  // Si la cola estaba vacía, la canción empieza a sonar.
                  content: Text(wasEmpty ? t.playNow : t.addedToQueue),
                  action: SnackBarAction(
                    label: t.queue,
                    onPressed: () => _goToQueue(context),
                  ),
                ),
              );
            },
          ),
          _Action(
            icon: isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            iconColor: isFavorite ? colors.primary : null,
            label: isFavorite ? t.favoriteRemove : t.favoriteAdd,
            onTap: () => ref.read(favoritesProvider.notifier).toggle(song.id),
          ),
          _Action(
            icon: Icons.playlist_add_rounded,
            label: t.addToPlaylist,
            onTap: () {
              Navigator.of(context).pop();
              _showPlaylistPicker(context, ref, song);
            },
          ),
        ]),
      ),
    );
  }

  void _goToQueue(BuildContext context) {
    final t = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(playerProvider);
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * .6,
            child: Column(children: [
              Text(t.queue, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Expanded(
                child: state.queue.isEmpty
                    ? Center(child: Text(t.queueEmpty))
                    : ListView.builder(
                        itemCount: state.queue.length,
                        itemBuilder: (context, index) => ListTile(
                          selected: index == state.queueIndex,
                          leading: Icon(
                            index == state.queueIndex
                                ? Icons.graphic_eq_rounded
                                : Icons.music_note_rounded,
                          ),
                          title: Text(
                            state.queue[index].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(state.queue[index].artist),
                          onTap: () async {
                            await ref
                                .read(audioHandlerProvider)
                                .skipToQueueItem(index);
                            if (context.mounted) Navigator.of(context).pop();
                          },
                        ),
                      ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Picker de listas: añade la canción a una existente o crea una nueva.
Future<void> _showPlaylistPicker(
  BuildContext context,
  WidgetRef ref,
  Song song,
) async {
  final t = AppStrings.of(context);
  final playlists = ref.read(playlistsProvider);
  final controller = ref.read(playlistsProvider.notifier);

  final choice = await showModalBottomSheet<_PlaylistChoice>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(t.addToPlaylist, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(t.playlistsEmpty, textAlign: TextAlign.center),
          ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: playlists.length,
            itemBuilder: (context, index) {
              final already = playlists[index].songIds.contains(song.id);
              return ListTile(
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(playlists[index].name),
                subtitle: Text(
                  '${playlists[index].songIds.length} ${t.songs}',
                ),
                trailing: already ? const Icon(Icons.check_rounded) : null,
                enabled: !already,
                onTap: () => Navigator.of(context).pop(_PlaylistChoice.existing(index)),
              );
            },
          ),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.add_rounded),
          title: Text(t.newPlaylist),
          onTap: () => Navigator.of(context).pop(const _PlaylistChoice.create()),
        ),
      ]),
    ),
  );

  if (choice == null || !context.mounted) return;

  var index = choice.index;
  if (index == null) {
    // Crear la lista y añadir la canción en el mismo paso.
    final name = await askText(
      context,
      title: t.newPlaylist,
      label: t.playlistName,
    );
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    await controller.create(name);
    index = ref.read(playlistsProvider).length - 1;
  }

  await controller.addSongs(index, {song.id});
  if (!context.mounted) return;
  final playlist = ref.read(playlistsProvider)[index];
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(t.addedToPlaylist(playlist.name))),
  );
}

/// Resultado del picker: lista existente (índice) o una nueva (null).
class _PlaylistChoice {
  const _PlaylistChoice.existing(this.index);
  const _PlaylistChoice.create() : index = null;

  final int? index;
}

/// Fila de acción con icono.
class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor),
      title: Text(label),
      onTap: onTap,
    );
  }
}
