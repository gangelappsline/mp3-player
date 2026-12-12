import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/song.dart';

/// Motor de audio de la app.
///
/// Es la única clase que habla con `just_audio`. Publica su estado a
/// `audio_service` (notificación, pantalla de bloqueo, Bluetooth, Android Auto)
/// y expone acciones para la UI. `main()` lo arranca con `AudioService.init`.
class SonataAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  SonataAudioHandler() {
    _player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object error, StackTrace stack) => onError?.call(error),
    );
    _configureSession();
  }

  final AudioPlayer _player = AudioPlayer(
    handleInterruptions: true,
    handleAudioSessionActivation: true,
  );

  List<Song> _songs = const [];
  bool _shuffle = false;
  AudioServiceRepeatMode _repeat = AudioServiceRepeatMode.none;

  /// La UI escucha aquí los errores de reproducción.
  void Function(Object error)? onError;

  /// Posición actual. La UI la consulta en un timer (ver `NowPlayingPage`).
  Duration get position => _player.position;

  /// Velocidad actual de reproducción.
  double get speed => _player.speed;

  /// Cola que está sonando (o preparada) en el motor.
  List<Song> get songs => _songs;

  Future<void> _configureSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  /// Reemplaza la cola y deja preparada la pista [startIndex] (sin reproducir:
  /// de eso se encarga `PlayerController.playQueue`). Si una fuente falla, se
  /// avisa por [onError] y la UI muestra un mensaje.
  Future<void> setQueue(List<Song> songs, {int startIndex = 0}) async {
    _songs = List<Song>.unmodifiable(songs);
    queue.add(_songs.map(_toMediaItem).toList(growable: false));

    if (_songs.isEmpty) {
      await _player.stop();
      mediaItem.add(null);
      _broadcastState(_player.playbackEvent);
      return;
    }

    final index = startIndex.clamp(0, _songs.length - 1);
    try {
      await _player.setAudioSources(
        [for (final song in _songs) AudioSource.uri(_uriOf(song), tag: _toMediaItem(song))],
        initialIndex: index,
        initialPosition: Duration.zero,
        useLazyPreparation: true,
      );
      mediaItem.add(_toMediaItem(_songs[index]));
    } catch (error) {
      debugPrint('No se pudo abrir la pista: $error');
      onError?.call(error);
    }
    _broadcastState(_player.playbackEvent);
  }

  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  static Uri _uriOf(Song song) {
    final uri = Uri.parse(song.uri);
    return uri.hasScheme ? uri : Uri.file(song.uri);
  }

  MediaItem _toMediaItem(Song song) => MediaItem(
        id: song.uri,
        title: song.title,
        artist: song.artist,
        album: song.album,
        duration: song.durationMs > 0 ? song.duration : null,
        extras: {'songId': song.id},
      );

  // ---- Acciones de audio_service (notificación y lockscreen) ----------------

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_player.hasNext) await _player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position > const Duration(seconds: 3) || !_player.hasPrevious) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _songs.length) return;
    await _player.seek(Duration.zero, index: index);
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode mode) async {
    _shuffle = mode != AudioServiceShuffleMode.none;
    await _player.setShuffleModeEnabled(_shuffle);
    _broadcastState(_player.playbackEvent);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode mode) async {
    _repeat = mode;
    await _player.setLoopMode(switch (mode) {
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all => LoopMode.all,
      _ => LoopMode.off,
    });
    _broadcastState(_player.playbackEvent);
  }

  /// Copia el estado de just_audio al `playbackState` que consume la app y el
  /// sistema. Se llama en cada evento, así que nunca queda desincronizado.
  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    final index = _player.currentIndex;
    if (index != null && index >= 0 && index < _songs.length) {
      mediaItem.add(_toMediaItem(_songs[index]));
    }
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: switch (_player.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: index,
      repeatMode: _repeat,
      shuffleMode: _shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    ));
  }
}
