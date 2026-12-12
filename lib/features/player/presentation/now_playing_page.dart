import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import '../../../core/l10n/app_strings.dart';
import 'providers/player_provider.dart';

class NowPlayingPage extends ConsumerStatefulWidget {
  const NowPlayingPage({super.key});
  @override
  ConsumerState<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends ConsumerState<NowPlayingPage> {
  double _speed = 1;
  @override
  Widget build(BuildContext context) {
    final media = ref.watch(currentMediaProvider).valueOrNull;
    final state = ref.watch(playbackStateProvider).valueOrNull;
    final handler = ref.read(playerHandlerProvider);
    final t = AppStrings.of(context);
    if (media == null) return Scaffold(appBar: AppBar(), body: Center(child: Text(t.noSongs)));
    final duration = media.duration ?? Duration.zero;
    final position = state?.updatePosition ?? Duration.zero;
    final songId = media.extras?['songId'] as int?;
    final favoriteIds = (Hive.box<dynamic>('library_cache').get('favorites') as List?)?.cast<int>() ?? <int>[];
    final isFavorite = songId != null && favoriteIds.contains(songId);
    return Scaffold(
      appBar: AppBar(leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32)), title: Text(t.nowPlaying), centerTitle: true,
        actions: [IconButton(tooltip: t.queue, onPressed: () => _showQueue(context), icon: const Icon(Icons.queue_music_rounded))]),
      body: SafeArea(child: LayoutBuilder(builder: (context, bounds) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 10, 28, 22),
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: bounds.maxHeight - 32), child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 4),
            AspectRatio(aspectRatio: 1, child: Hero(tag: 'current-art', child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primaryContainer, Theme.of(context).colorScheme.tertiaryContainer], begin: Alignment.topLeft, end: Alignment.bottomRight), boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: .16), blurRadius: 38, offset: const Offset(0, 18))]),
              child: const Icon(Icons.album_rounded, size: 160),
            ))),
            const SizedBox(height: 24),
            Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(media.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text('${media.artist ?? ''}  ·  ${media.album ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium)])), IconButton(onPressed: songId == null ? null : () => _toggleFavorite(songId, favoriteIds), icon: Icon(isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: isFavorite ? Theme.of(context).colorScheme.primary : null, size: 28))]),
            const SizedBox(height: 12),
            Slider(value: duration.inMilliseconds == 0 ? 0 : position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble(), max: duration.inMilliseconds == 0 ? 1 : duration.inMilliseconds.toDouble(), onChanged: (value) => handler.seek(Duration(milliseconds: value.round()))),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_time(position), style: Theme.of(context).textTheme.labelMedium), Text(_time(duration), style: Theme.of(context).textTheme.labelMedium)]),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(onPressed: () => handler.setShuffleMode(state?.shuffleMode == AudioServiceShuffleMode.none ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none), icon: Icon(Icons.shuffle_rounded, color: state?.shuffleMode != AudioServiceShuffleMode.none ? Theme.of(context).colorScheme.primary : null)),
              IconButton(onPressed: handler.skipToPrevious, icon: const Icon(Icons.skip_previous_rounded, size: 38)),
              FilledButton(onPressed: () => state?.playing == true ? handler.pause() : handler.play(), style: FilledButton.styleFrom(shape: const CircleBorder(), padding: const EdgeInsets.all(20)), child: Icon(state?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 38)),
              IconButton(onPressed: handler.skipToNext, icon: const Icon(Icons.skip_next_rounded, size: 38)),
              IconButton(onPressed: () => handler.setRepeatMode(switch (state?.repeatMode) { AudioServiceRepeatMode.none => AudioServiceRepeatMode.all, AudioServiceRepeatMode.all => AudioServiceRepeatMode.one, _ => AudioServiceRepeatMode.none }), icon: Icon(state?.repeatMode == AudioServiceRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: state?.repeatMode != AudioServiceRepeatMode.none ? Theme.of(context).colorScheme.primary : null)),
            ]),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [const Icon(Icons.speed_rounded, size: 18), const SizedBox(width: 6), DropdownButton<double>(value: _speed, underline: const SizedBox.shrink(), items: [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2].map((v) => DropdownMenuItem(value: v, child: Text('${v}x'))).toList(), onChanged: (v) { if (v != null) { setState(() => _speed = v); handler.player.setSpeed(v); } })]),
          ],
        )),
      ))),
    );
  }

  Future<void> _toggleFavorite(int id, List<int> current) async {
    final next = [...current];
    if (next.contains(id)) { next.remove(id); } else { next.add(id); }
    await Hive.box<dynamic>('library_cache').put('favorites', next);
    if (mounted) setState(() {});
  }

  String _time(Duration d) => '${d.inMinutes}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  void _showQueue(BuildContext context) {
    final queue = ref.read(playerHandlerProvider).queue.value;
    showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (context) => SizedBox(height: 440, child: Column(children: [Padding(padding: const EdgeInsets.all(16), child: Text(AppStrings.of(context).queue, style: Theme.of(context).textTheme.titleLarge)), Expanded(child: ListView.builder(itemCount: queue.length, itemBuilder: (context, index) { final item = queue[index]; return ListTile(title: Text(item.title), subtitle: Text(item.artist ?? ''), onTap: () { ref.read(playerHandlerProvider).skipToQueueItem(index); Navigator.pop(context); }); }))])));
  }
}
