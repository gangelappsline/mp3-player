import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/strings.dart';
import '../../data/song.dart';
import '../../services/favorites.dart';
import '../../widgets/song_actions_sheet.dart';
import '../../widgets/song_tile.dart';
import 'beat.dart';
import 'live_cover.dart';
import 'player_provider.dart';

/// Pantalla de reproducción completa: carátula animada, progreso, controles y
/// cola.
///
/// La carátula reacciona a la música y **se desliza en horizontal** para pasar
/// por los distintos efectos ([LiveStyle]): vinilo, ondas, órbitas,
/// ecualizador y portada clásica.
class NowPlayingPage extends ConsumerStatefulWidget {
  const NowPlayingPage({super.key});

  @override
  ConsumerState<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends ConsumerState<NowPlayingPage>
    with SingleTickerProviderStateMixin {
  final PageController _pages = PageController();
  late final BeatClock _clock;
  int _styleIndex = 0;

  LiveStyle get _style => LiveStyle.values[_styleIndex];

  @override
  void initState() {
    super.initState();
    _clock = BeatClock(vsync: this);
  }

  @override
  void dispose() {
    _clock.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
    final shape = ref.watch(songShapeProvider(song.id));

    // La carátula se mueve con la música; si el sistema pide menos animaciones
    // (accesibilidad > Eliminar animaciones) se queda quieta.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _clock
      ..bpm = shape.bpm
      ..sync(
        position: position,
        playing: playing,
        speed: speed,
        animate: !reduceMotion,
      );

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
            tooltip: t.effectsTitle,
            onPressed: () => _showEffects(context),
            icon: Icon(_style.icon),
          ),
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
                      _CoverPager(
                        controller: _pages,
                        clock: _clock,
                        shape: shape,
                        playing: playing,
                        song: song,
                        onPageChanged: (index) =>
                            setState(() => _styleIndex = index),
                      ),
                      const SizedBox(height: 12),
                      _EffectDots(
                        current: _styleIndex,
                        onSelected: (index) {
                          _pages.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 380),
                            curve: Curves.easeOutCubic,
                          );
                        },
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.effectsHint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _style.label(t),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Un cambio de pista hace que el título entre
                              // deslizándose en vez de aparecer de golpe.
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 300),
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, .35),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                                child: Text(
                                  song.title,
                                  key: ValueKey(song.id),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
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
                          icon: _HeartBurst(
                            active: isFavorite,
                            child: Icon(
                              isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: isFavorite ? colors.primary : null,
                              size: 28,
                            ),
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
                        _PlayButton(playing: playing, onPressed: player.togglePlay),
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

  /// Selector de efectos en una hoja inferior (alternativa accesible al swipe).
  void _showEffects(BuildContext context) {
    final t = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.effectsTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final style in LiveStyle.values)
                ChoiceChip(
                  avatar: Icon(style.icon, size: 18),
                  label: Text(style.label(t)),
                  selected: style.index == _styleIndex,
                  onSelected: (_) {
                    _pages.animateToPage(
                      style.index,
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                    );
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
        ]),
      ),
    );
  }

  /// Cola actual en una hoja inferior: tocar una pista salta a ella y
  /// deslizar a los lados (o el menú) la quita de la cola.
  void _showQueue(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(playerProvider);
          final player = ref.read(playerProvider.notifier);
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * .65,
            child: Column(children: [
              ListTile(
                title: Text(t.queue, style: Theme.of(context).textTheme.titleLarge),
                subtitle: state.queue.isEmpty
                    ? null
                    : Text('${state.queue.length} ${t.songs}'),
                trailing: state.queue.isEmpty
                    ? null
                    : IconButton(
                        tooltip: t.clearQueue,
                        onPressed: player.clearQueue,
                        icon: const Icon(Icons.delete_sweep_rounded),
                      ),
              ),
              const Divider(height: 1),
              Expanded(
                child: state.queue.isEmpty
                    ? Center(child: Text(t.queueEmpty))
                    : ListView.builder(
                        itemCount: state.queue.length,
                        itemBuilder: (context, index) {
                          final song = state.queue[index];
                          final current = index == state.queueIndex;
                          return Dismissible(
                            key: ValueKey('${song.id}-$index'),
                            direction: DismissDirection.horizontal,
                            onDismissed: (_) => player.removeFromQueue(index),
                            background: const _QueueSwipeBackground(
                              alignment: Alignment.centerLeft,
                            ),
                            secondaryBackground: const _QueueSwipeBackground(
                              alignment: Alignment.centerRight,
                            ),
                            child: SongTile(
                              song: song,
                              selected: current,
                              trailing: current
                                  ? Text(
                                      t.nowPlaying,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color:
                                                Theme.of(context).colorScheme.primary,
                                          ),
                                    )
                                  : null,
                              onTap: () => ref
                                  .read(audioHandlerProvider)
                                  .skipToQueueItem(index),
                              onLongPress: () => showSongActions(
                                context,
                                ref,
                                song,
                                onPlay: () => player.playQueue([song]),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Fondo que aparece bajo una fila de la cola al deslizarla: deja claro que
/// se va a quitar (y no a reproducir).
class _QueueSwipeBackground extends StatelessWidget {
  const _QueueSwipeBackground({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: colors.errorContainer,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Icon(Icons.playlist_remove_rounded, color: colors.onErrorContainer),
    );
  }
}

/// Página deslizable con los efectos de la carátula.
///
/// Mientras se arrastra, la tarjeta se inclina en 3D y la siguiente asoma con
/// un degradado a negro ("cover flow" minimalista).
class _CoverPager extends StatelessWidget {
  const _CoverPager({
    required this.controller,
    required this.clock,
    required this.shape,
    required this.playing,
    required this.song,
    required this.onPageChanged,
  });

  final PageController controller;
  final BeatClock clock;
  final SongShape shape;
  final bool playing;
  final Song song;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1,
      child: PageView(
        controller: controller,
        onPageChanged: onPageChanged,
        physics: const BouncingScrollPhysics(),
        children: [
          for (final style in LiveStyle.values)
            _TiltCard(
              controller: controller,
              index: style.index,
              child: AnimatedBuilder(
                animation: clock,
                builder: (context, _) => Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: colors.primary
                            .withValues(alpha: .18 + .18 * clock.energy),
                        blurRadius: 38 + 24 * clock.energy,
                        spreadRadius: 2 * clock.energy,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: LiveCover(
                    clock: clock,
                    shape: shape,
                    style: style,
                    playing: playing,
                    title: song.title,
                    artist: song.artist,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Inclina y encoge la tarjeta según lo lejos que esté del centro del carrusel.
class _TiltCard extends StatelessWidget {
  const _TiltCard({
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        // La página actual puede ser fraccionaria mientras se arrastra.
        final page = controller.hasClients
            ? (controller.page ?? controller.initialPage.toDouble())
            : controller.initialPage.toDouble();
        final delta = (page - index).clamp(-1.5, 1.5);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0012)
            ..rotateY(delta * .35)
            ..scale(1 - .06 * delta.abs()),
          child: Opacity(opacity: (1 - .25 * delta.abs()).clamp(0.0, 1.0)),
        );
      },
      child: child,
    );
  }
}

/// Bolitas de posición del carrusel de efectos.
class _EffectDots extends StatelessWidget {
  const _EffectDots({required this.current, required this.onSelected});

  final int current;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < LiveStyle.values.length; i++)
          GestureDetector(
            onTap: () => onSelected(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 6,
              width: i == current ? 22 : 6,
              decoration: BoxDecoration(
                color: i == current
                    ? colors.primary
                    : colors.onSurface.withValues(alpha: .22),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    );
  }
}

/// Botón de play con pulso: late al ritmo cuando está reproduciendo.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.onPressed});

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      // Al pausar, "late" mientras se encoge hasta su tamaño normal.
      tween: Tween(begin: playing ? 1.03 : 1.035, end: 1),
      duration: Duration(milliseconds: playing ? 1100 : 240),
      curve: playing ? Curves.easeInOut : Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          shape: const CircleBorder(),
          padding: const EdgeInsets.all(20),
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: playing ? 6 : 0,
          shadowColor: colors.primary.withValues(alpha: .5),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            key: ValueKey(playing),
            size: 38,
          ),
        ),
      ),
    );
  }
}

/// Pequeño "pop" al marcar/desmarcar el corazón.
class _HeartBurst extends StatefulWidget {
  const _HeartBurst({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_HeartBurst> createState() => _HeartBurstState();
}

class _HeartBurstState extends State<_HeartBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.45), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 1.45, end: 1), weight: 70),
  ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void didUpdateWidget(covariant _HeartBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: _scale,
        child: widget.child,
      );
}
