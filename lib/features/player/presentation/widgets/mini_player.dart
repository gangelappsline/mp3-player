import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_strings.dart';
import '../providers/player_provider.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, required this.onExpand});
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref.watch(currentMediaProvider).valueOrNull;
    final playback = ref.watch(playbackStateProvider).valueOrNull;
    if (media == null) return const SizedBox.shrink();
    final handler = ref.read(playerHandlerProvider);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: InkWell(
        onTap: onExpand,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LinearProgressIndicator(
            minHeight: 2,
            value: media.duration == null || media.duration!.inMilliseconds == 0
                ? null
                : ((playback?.updatePosition.inMilliseconds ?? 0) / media.duration!.inMilliseconds).clamp(0.0, 1.0),
          ),
          SizedBox(height: 64, child: Row(children: [
            const SizedBox(width: 14),
            Container(width: 42, height: 42, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.album_rounded)),
            const SizedBox(width: 12),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(media.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(media.artist ?? AppStrings.of(context).appName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
            ])),
            IconButton(tooltip: AppStrings.of(context).nowPlaying, onPressed: handler.skipToPrevious, icon: const Icon(Icons.skip_previous_rounded)),
            IconButton(onPressed: () => playback?.playing == true ? handler.pause() : handler.play(), icon: Icon(playback?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30)),
            const SizedBox(width: 8),
          ])),
        ]),
      ),
    );
  }
}
