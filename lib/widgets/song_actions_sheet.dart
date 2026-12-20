import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/song.dart';
import '../features/player/player_provider.dart';
import '../services/covers.dart';
import '../services/favorites.dart';
import '../services/playlists.dart';
import 'text_prompt.dart';

/// Muestra las acciones de una canción (mantener pulsada una fila).
///
/// [onPlay] permite que cada pantalla decida qué significa "Reproducir" (por
/// ejemplo, arrancar la cola con el contexto de su lista). Sin él, la canción
/// se reproduce sola.
///
/// La hoja recibe el `ProviderContainer` y no el `WidgetRef` de la fila: la
/// fila puede desaparecer (cambio de pestaña, hoja cerrada, lista filtrada)
/// mientras la hoja sigue abierta, y usar su `ref` después lanzaría
/// «Cannot use ref after the widget was disposed».
Future<void> showSongActions(
  BuildContext context,
  WidgetRef ref,
  Song song, {
  VoidCallback? onPlay,
}) {
  final container = ProviderScope.containerOf(context);
  return _openSongActions(context, container, song, onPlay: onPlay);
}

/// Variante para widgets que ya tienen el contenedor a mano.
Future<void> _openSongActions(
  BuildContext context,
  ProviderContainer container,
  Song song, {
  VoidCallback? onPlay,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => UncontrolledProviderScope(
      container: container,
      child: _SongActionsSheet(song: song, onPlay: onPlay),
    ),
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
    final cover = ref.watch(songCoverProvider(song));

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Encabezado con la canción que se está manipulando (con su carátula
          // descargada si la hay).
          ListTile(
            leading: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: cover.when(
                data: (file) => file == null
                    ? Icon(Icons.music_note_rounded, color: colors.primary)
                    : Image.file(file, fit: BoxFit.cover, width: 46, height: 46),
                loading: () => Icon(Icons.music_note_rounded, color: colors.primary),
                error: (_, __) => Icon(Icons.music_note_rounded, color: colors.primary),
              ),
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
              // Se captura antes de cerrar: el SnackBar se pinta en el
              // `ScaffoldMessenger` de la app y el contexto de la hoja deja de
              // ser válido en cuanto se hace `pop`.
              final messenger = ScaffoldMessenger.of(context);
              final wasEmpty = !ref.read(playerProvider).hasQueue;
              Navigator.of(context).pop();
              await ref.read(playerProvider.notifier).enqueue(song);
              if (!context.mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  // Si la cola estaba vacía, la canción empieza a sonar.
                  duration: const Duration(seconds: 3),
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
              final container = ProviderScope.containerOf(context);
              Navigator.of(context).pop();
              _showPlaylistPicker(context, container, song);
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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      '${t.queue} · ${state.queue.length}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ]),
              ),
              const Divider(height: 1),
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
                          onTap: () => ref
                              .read(audioHandlerProvider)
                              .skipToQueueItem(index),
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
  ProviderContainer container,
  Song song,
) async {
  final t = AppStrings.of(context);
  final playlists = container.read(playlistsProvider);
  final controller = container.read(playlistsProvider.notifier);
  // Se toma antes de abrir nada: la hoja de acciones ya se cerró y su contexto
  // no sirve para pintar el aviso final.
  final messenger = ScaffoldMessenger.of(context);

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
            // Sin listas el ListView no pinta nada; el mensaje de arriba ya
            // explica qué hacer.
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

  int? index = choice.index;
  var playlistName = index == null ? '' : playlists[index].name;

  if (index == null) {
    // Crear la lista y añadir la canción en el mismo paso.
    final name = await askText(
      context,
      title: t.newPlaylist,
      label: t.playlistName,
    );
    final clean = name?.trim() ?? '';
    if (clean.isEmpty) return;
    await controller.create(clean);
    playlistName = clean;
    // El índice se busca por nombre: `create` no devuelve la posición y la
    // lista puede haberse reordenado mientras el diálogo estaba abierto.
    index = container
        .read(playlistsProvider)
        .indexWhere((playlist) => playlist.name == clean);
    if (index < 0) return;
  }

  await controller.addSongs(index, {song.id});
  messenger.showSnackBar(
    SnackBar(content: Text(t.addedToPlaylist(playlistName))),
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
