import 'package:flutter/material.dart';

import '../../features/library/domain/song.dart';

class SongTile extends StatelessWidget {
  const SongTile({super.key, required this.song, required this.onTap, this.trailing});
  final Song song;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.music_note_rounded, color: Theme.of(context).colorScheme.primary),
        ),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${song.artist}  ·  ${song.album}', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: trailing ?? Text(_duration(song.durationMs), style: Theme.of(context).textTheme.labelMedium),
      );

  static String _duration(int ms) {
    final minutes = Duration(milliseconds: ms).inMinutes;
    final seconds = Duration(milliseconds: ms).inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
