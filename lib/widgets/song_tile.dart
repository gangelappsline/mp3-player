import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/song.dart';

/// Fila de canción reutilizada por biblioteca, inicio, listas y cola.
class SongTile extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
        child: Icon(
          selected ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
          color: colors.primary,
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
