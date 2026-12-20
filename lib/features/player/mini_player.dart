import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../services/covers.dart';
import 'player_provider.dart';

/// Barra de reproducción que se muestra sobre la navegación en todas las tabs.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, required this.onExpand});

  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(playerProvider.select((s) => s.current));
    if (song == null) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    final playing = ref.watch(playerProvider.select((s) => s.playing));
    final position = ref.watch(playerProvider.select((s) => s.position));
    final player = ref.read(playerProvider.notifier);
    final cover = ref.watch(songCoverProvider(song));
    final progress = song.durationMs <= 0
        ? 0.0
        : (position.inMilliseconds / song.durationMs).clamp(0.0, 1.0);

    return Material(
      color: colors.surfaceContainerHigh,
      child: InkWell(
        onTap: onExpand,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // La barra de progreso usa el degradado de la marca.
          Container(
            height: 2,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progress,
              child: const DecoratedBox(
                decoration: BoxDecoration(gradient: AppTheme.brandGradient),
                child: SizedBox(height: 2, width: double.infinity),
              ),
            ),
          ),
          SizedBox(
            height: 64,
            child: Row(children: [
              const SizedBox(width: 14),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: AppTheme.brandGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                // Carátula descargada de la canción; si no hay, el icono de marca.
                child: cover.when(
                  data: (file) => file == null
                      ? const Icon(Icons.album_rounded, color: AppTheme.onBrand)
                      : Image.file(file, fit: BoxFit.cover, width: 42, height: 42),
                  loading: () => const Icon(Icons.album_rounded, color: AppTheme.onBrand),
                  error: (_, __) => const Icon(Icons.album_rounded, color: AppTheme.onBrand),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '${song.artist} · ${formatPosition(position)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: AppStrings.of(context).nowPlaying,
                onPressed: player.togglePlay,
                icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 30),
              ),
              const SizedBox(width: 8),
            ]),
          ),
        ]),
      ),
    );
  }
}
