import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio_handler.dart';
import '../../data/song.dart';
import '../../services/settings.dart';
import 'beat.dart';

/// Se sobreescribe en `main()` con el handler ya iniciado por audio_service.
/// Las pruebas pueden pasar un doble.
final audioHandlerProvider = Provider<AudixaAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider se sobreescribe en main()');
});

/// Estado de la reproducción, listo para pintar en la UI.
class PlayerState {
  const PlayerState({
    this.queue = const [],
    this.queueIndex = 0,
    this.playing = false,
    this.position = Duration.zero,
    this.processing = AudioProcessingState.idle,
    this.shuffle = false,
    this.repeat = AudioServiceRepeatMode.none,
    this.speed = 1.0,
    this.error,
  });

  final List<Song> queue;
  final int queueIndex;
  final bool playing;
  final Duration position;
  final AudioProcessingState processing;
  final bool shuffle;
  final AudioServiceRepeatMode repeat;
  final double speed;

  /// Texto de error que la UI muestra si una pista no se puede reproducir.
  final String? error;

  bool get hasQueue => queue.isNotEmpty;

  /// La pista que suena ahora (null si la cola está vacía).
  Song? get current => hasQueue ? queue[queueIndex.clamp(0, queue.length - 1)] : null;

  bool get canSkipNext => queueIndex < queue.length - 1;
  bool get canSkipPrevious => queueIndex > 0;

  PlayerState copyWith({
    List<Song>? queue,
    int? queueIndex,
    bool? playing,
    Duration? position,
    AudioProcessingState? processing,
    bool? shuffle,
    AudioServiceRepeatMode? repeat,
    double? speed,
    String? error,
    bool clearError = false,
  }) =>
      PlayerState(
        queue: queue ?? this.queue,
        queueIndex: queueIndex ?? this.queueIndex,
        playing: playing ?? this.playing,
        position: position ?? this.position,
        processing: processing ?? this.processing,
        shuffle: shuffle ?? this.shuffle,
        repeat: repeat ?? this.repeat,
        speed: speed ?? this.speed,
        error: clearError ? null : error ?? this.error,
      );
}

/// Une los eventos del `AudixaAudioHandler` en un único estado de Riverpod y
/// expone las acciones que usa la UI.
class PlayerController extends Notifier<PlayerState> {
  Timer? _ticker;

  AudixaAudioHandler get _handler => ref.read(audioHandlerProvider);

  @override
  PlayerState build() {
    final subscription = _handler.playbackState.listen(_onPlaybackState);
    _handler.onError = (error) => state = state.copyWith(error: error.toString());

    // playbackState solo emite cuando cambia algo; la barra de progreso necesita
    // la posición real, así que se consulta 4 veces por segundo.
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (state.playing) state = state.copyWith(position: _handler.position);
    });

    ref.onDispose(() {
      _ticker?.cancel();
      subscription.cancel();
      _handler.onError = null;
    });

    // La cola no vive en playbackState: si el reproductor ya tenía una cola
    // (la UI se reconstruyó), se recupera aquí.
    return PlayerState(queue: _handler.songs);
  }

  void _onPlaybackState(PlaybackState value) {
    state = state.copyWith(
      queueIndex: value.queueIndex ?? state.queueIndex,
      playing: value.playing,
      position: _handler.position,
      processing: value.processingState,
      shuffle: value.shuffleMode != AudioServiceShuffleMode.none,
      repeat: value.repeatMode,
      speed: value.speed,
      clearError: value.processingState != AudioProcessingState.error,
    );
  }

  /// Reemplaza la cola y empieza a sonar en [startIndex].
  Future<void> playQueue(List<Song> songs, {int startIndex = 0}) async {
    if (songs.isEmpty) return;
    final index = startIndex.clamp(0, songs.length - 1);
    state = state.copyWith(queue: songs, queueIndex: index, clearError: true);
    // setQueue ya prepara las fuentes; si una falla, `_guard` la muestra como
    // error y no se intenta reproducir.
    await _guard(() async {
      await _handler.setQueue(songs, startIndex: index);
      await _handler.play();
    });
  }

  /// Añade [song] al final de la cola sin cortar la reproducción.
  ///
  /// Si aún no hay cola, la prepara y empieza a sonar (es lo que espera el
  /// usuario al pedir "agregar a la cola" sin nada reproduciéndose).
  Future<void> enqueue(Song song, {bool autoPlay = false}) async {
    if (!state.hasQueue) {
      await playQueue([song]);
      return;
    }

    // La UI se actualiza al instante; si el motor falla, `_guard` publica el
    // error y el siguiente evento de reproducción resincroniza el estado.
    state = state.copyWith(queue: [...state.queue, song], clearError: true);

    await _guard(() => _handler.addToQueue(song));
    if (autoPlay) await _guard(_handler.play);
  }

  /// Añade varias canciones al final de la cola, en orden.
  Future<void> enqueueAll(List<Song> songs, {bool autoPlay = false}) async {
    if (songs.isEmpty) return;
    if (!state.hasQueue) {
      await playQueue(songs);
      return;
    }
    state = state.copyWith(queue: [...state.queue, ...songs], clearError: true);
    await _guard(() async {
      for (final song in songs) {
        await _handler.addToQueue(song);
      }
    });
    if (autoPlay) await _guard(_handler.play);
  }

  /// Quita la pista [index] de la cola (y el motor salta si era la actual).
  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    await _guard(() async {
      // No se usa la cola del motor: si quitar la pista falla, el estado de la
      // UI no debe quedarse mostrando una cola que ya no suena.
      await _handler.removeFromQueue(index);
    });
    state = state.copyWith(queue: _handler.songs);
  }

  /// Vacía la cola y detiene la reproducción.
  Future<void> clearQueue() async {
    await _guard(_handler.clearQueue);
    state = state.copyWith(queue: const [], queueIndex: 0, playing: false);
  }

  Future<void> togglePlay() =>
      _guard(state.playing ? _handler.pause : _handler.play);

  Future<void> next() async {
    final mayWrap = state.repeat == AudioServiceRepeatMode.all;
    if (state.canSkipNext || mayWrap) await _guard(_handler.skipToNext);
  }

  Future<void> previous() => _guard(_handler.skipToPrevious);

  Future<void> seek(Duration position) => _guard(() => _handler.seek(position));

  Future<void> toggleShuffle() async {
    final next = !state.shuffle;
    await _guard(() => _handler.setShuffleMode(
          next ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
        ));
    // Se guarda en los ajustes: si la sesión acaba en aleatorio, la siguiente
    // también empieza en aleatorio.
    await ref.read(settingsProvider.notifier).setShuffle(next);
  }

  /// none → all → one → none
  Future<void> cycleRepeat() async {
    final next = switch (state.repeat) {
      AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
      AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
      _ => AudioServiceRepeatMode.none,
    };
    await _guard(() => _handler.setRepeatMode(next));
    await ref.read(settingsProvider.notifier).setRepeat(next);
  }

  Future<void> setSpeed(double speed) async {
    final clamped = speed.clamp(Settings.minSpeed, Settings.maxSpeed).toDouble();
    await _guard(() => _handler.setSpeed(clamped));
    state = state.copyWith(speed: clamped);
    await ref.read(settingsProvider.notifier).setSpeed(clamped);
  }

  /// Ejecuta una acción del motor sin dejar excepciones sin manejar: si algo
  /// falla, se muestra como [PlayerState.error].
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      state = state.copyWith(error: error.toString());
    }
  }

  void clearError() => state = state.copyWith(clearError: true);
}

final playerProvider =
    NotifierProvider<PlayerController, PlayerState>(PlayerController.new);

/// Forma visual (tempo y patrones) de una canción. Es estable por `Song.id`,
/// así que la misma pista dibuja siempre el mismo patrón.
final songShapeProvider = Provider.family<SongShape, int>(
  (ref, id) => SongShape.forSong(id),
);
