import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../data/song.dart';
import '../services/covers.dart';

/// Fila de canción reutilizada por biblioteca, inicio, listas y cola.
///
/// A la izquierda muestra la **carátula descargada** de la canción cuando hay
/// (se baja de Internet Archive por título y artista, con caché en disco); si
/// aún no está o falla, se ve la nota musical de siempre.
class SongTile extends ConsumerWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.onLongPress,
    this.trailing,
    this.selected = false,
  });

  final Song song;
  final VoidCallback onTap;

  /// Mantener pulsada la fila (por defecto, la biblioteca muestra las acciones
  /// de la canción). Si es `null`, [ListTile] no se hace "pulsable largo".
  final VoidCallback? onLongPress;

  /// Widget a la derecha (por ejemplo un botón). Por defecto muestra la duración.
  final Widget? trailing;

  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final cover = ref.watch(songCoverProvider(song));
    final icon = Icon(
      selected ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
      color: colors.primary,
    );
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: selected ? colors.primaryContainer : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: cover.when(
          data: (file) => file == null
              ? icon
              : Image.file(file, fit: BoxFit.cover, width: 46, height: 46),
          loading: () => icon,
          error: (_, __) => icon,
        ),
      ),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${song.artist} · ${song.album}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing ??
          Text(
            formatDuration(song.durationMs),
            style: Theme.of(context).textTheme.labelMedium,
          ),
    );
  }
}
