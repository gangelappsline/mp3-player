import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/strings.dart';
import '../../services/favorites.dart';
import '../../widgets/song_tile.dart';
import 'player_provider.dart';

/// Pantalla de reproducción completa: carátula, progreso, controles y cola.
class NowPlayingPage extends ConsumerWidget {
  const NowPlayingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final song = ref.watch(playerProvider.select((s) => s.current));

    if (song == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(t.noSongs)));
    }

    final player = ref.read(playerProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final playing = ref.watch(playerProvider.select((s) => s.playing));
    final position = ref.watch(playerProvider.select((s) => s.position));
    final shuffle = ref.watch(playerProvider.select((s) => s.shuffle));
    final repeat = ref.watch(playerProvider.select((s) => s.repeat));
    final speed = ref.watch(playerProvider.select((s) => s.speed));
    final isFavorite = ref.watch(favoritesProvider).contains(song.id);
    final durationMs = song.durationMs;
    final progress = durationMs <= 0
        ? 0.0
        : (position.inMilliseconds / durationMs).clamp(0.0, 1.0);

    // Avisa si una pista no se puede reproducir (archivo movido o corrupto).
    ref.listen(playerProvider.select((s) => s.error), (_, error) {
      if (error == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.playbackError)),
      );
      player.clearError();
    });

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
        ),
        centerTitle: true,
        title: Text(t.nowPlaying),
        actions: [
          IconButton(
            tooltip: t.queue,
            onPressed: () => _showQueue(context, ref),
            icon: const Icon(Icons.queue_music_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          // Barra fina de progreso siempre visible sobre el contenido.
          LinearProgressIndicator(minHeight: 3, value: progress),
          Expanded(
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 10, 28, 22),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: bounds.maxHeight - 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(height: 4),
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: LinearGradient(
                              colors: [colors.primaryContainer, colors.tertiaryContainer],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: colors.primary.withValues(alpha: .16),
                                blurRadius: 38,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.album_rounded, size: 160),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${song.artist} · ${song.album}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isFavorite ? t.favoriteRemove : t.favoriteAdd,
                          onPressed: () =>
                              ref.read(favoritesProvider.notifier).toggle(song.id),
                          icon: Icon(
                            isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: isFavorite ? colors.primary : null,
                            size: 28,
                          ),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      Slider(
                        value: position.inMilliseconds.clamp(0, durationMs).toDouble(),
                        max: durationMs > 0 ? durationMs.toDouble() : 1,
                        onChanged: durationMs <= 0
                            ? null
                            : (value) => player.seek(Duration(milliseconds: value.round())),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(formatPosition(position),
                              style: Theme.of(context).textTheme.labelMedium),
                          Text(formatDuration(durationMs),
                              style: Theme.of(context).textTheme.labelMedium),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        IconButton(
                          tooltip: t.shuffle,
                          onPressed: player.toggleShuffle,
                          icon: Icon(Icons.shuffle_rounded,
                              color: shuffle ? colors.primary : null),
                        ),
                        IconButton(
                          onPressed: player.previous,
                          icon: const Icon(Icons.skip_previous_rounded, size: 38),
                        ),
                        FilledButton(
                          onPressed: player.togglePlay,
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(20),
                          ),
                          child: Icon(
                            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 38,
                          ),
                        ),
                        IconButton(
                          onPressed: player.next,
                          icon: const Icon(Icons.skip_next_rounded, size: 38),
                        ),
                        IconButton(
                          tooltip: t.repeat,
                          onPressed: player.cycleRepeat,
                          icon: Icon(
                            repeat == AudioServiceRepeatMode.one
                                ? Icons.repeat_one_rounded
                                : Icons.repeat_rounded,
                            color: repeat == AudioServiceRepeatMode.none
                                ? null
                                : colors.primary,
                          ),
                        ),
                      ]),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text(t.speed, style: Theme.of(context).textTheme.labelMedium),
                        const SizedBox(width: 8),
                        DropdownButton<double>(
                          value: speed,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final value in const [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
                              DropdownMenuItem(value: value, child: Text('${value}x')),
                          ],
                          onChanged: (value) {
                            if (value != null) player.setSpeed(value);
                          },
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  /// Cola actual en una hoja inferior; tocar una pista salta a ella.
  void _showQueue(BuildContext context, WidgetRef ref) {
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
                        itemBuilder: (context, index) => SongTile(
                          song: state.queue[index],
                          selected: index == state.queueIndex,
                          onTap: () async {
                            await ref.read(audioHandlerProvider).skipToQueueItem(index);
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
