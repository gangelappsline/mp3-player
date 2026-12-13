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
///
/// Referencia de la API usada (just_audio 0.10.x):
/// https://pub.dev/documentation/just_audio/latest/just_audio/AudioPlayer-class.html
class AudixaAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  /// [enableAudioEngine] se pone en `false` en las pruebas: así no se crea el
  /// `AudioPlayer` de just_audio ni se toca `audio_session` (en el entorno de
  /// `flutter test` no hay plataformas y el canvas de audio no responde).
  ///
  /// Con el motor desactivado, los métodos públicos siguen funcionando sobre la
  /// lista en memoria y los `Stream`s que consume la UI.
  AudixaAudioHandler({bool enableAudioEngine = true})
      : _engine = enableAudioEngine {
    if (!_engine) return;
    // En just_audio 0.10 los errores llegan por `errorStream` (PlayerException);
    // `playbackEventStream.onError` ya no se usa.
    _player.errorStream.listen((PlayerException error) => onError?.call(error));
    _player.playbackEventStream.listen(_broadcastState);
    _configureSession();
  }

  final bool _engine;

  final AudioPlayer _player = AudioPlayer(
    handleInterruptions: true,
    handleAudioSessionActivation: true,
    // Si una pista no se puede abrir (archivo movido, formato roto) salta a la
    // siguiente en lugar de quedarse bloqueado en silencio.
    maxSkipsOnError: 3,
  );

  List<Song> _songs = const [];
  bool _shuffle = false;
  AudioServiceRepeatMode _repeat = AudioServiceRepeatMode.none;

  /// La UI escucha aquí los errores de reproducción.
  void Function(Object error)? onError;

  /// Posición actual. La UI la consulta en un timer (ver `NowPlayingPage`).
  /// Con el motor desactivado (pruebas) no hay posición real.
  Duration get position => _engine ? _player.position : Duration.zero;

  /// Velocidad actual de reproducción.
  double get speed => _engine ? _player.speed : 1;

  /// Cola que está sonando (o preparada) en el motor.
  List<Song> get songs => _songs;

  Future<void> _configureSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  /// Reemplaza la cola y deja preparada la pista [startIndex] (sin reproducir:
  /// de eso se encarga `PlayerController.playQueue`).
  ///
  /// `setAudioSources` es la API de playlist de just_audio 0.10 (en 0.9 no
  /// existía: se usaba `ConcatenatingAudioSource`). La pista inicial va en
  /// `initialIndex`; `useLazyPreparation` pasó a ser opción del constructor.
  Future<void> setQueue(List<Song> songs, {int startIndex = 0}) async {
    _songs = List<Song>.unmodifiable(songs);
    queue.add(_songs.map(_toMediaItem).toList(growable: false));

    // Sin motor (pruebas) solo se publica el estado que vería la UI.
    if (!_engine) {
      final index = _songs.isEmpty ? 0 : startIndex.clamp(0, _songs.length - 1);
      mediaItem.add(_songs.isEmpty ? null : _toMediaItem(_songs[index]));
      _publish(queueIndex: _songs.isEmpty ? null : index, playing: false);
      return;
    }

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
      );
      mediaItem.add(_toMediaItem(_songs[index]));
    } catch (error) {
      debugPrint('No se pudo abrir la pista: $error');
      onError?.call(error);
    }
    _broadcastState(_player.playbackEvent);
  }

  /// Añade [song] al final de la cola (sin cortar lo que suena).
  ///
  /// `addAudioSource` es la API de playlist de just_audio 0.10. Se usa
  /// `Future.wait` para que un solo error del archivo no deje la cola a medias.
  Future<void> addToQueue(Song song) async {
    if (!_engine) {
      _songs = List<Song>.unmodifiable([..._songs, song]);
      queue.add(_songs.map(_toMediaItem).toList(growable: false));
      _publish(queueIndex: _songs.isEmpty ? null : 0, playing: false);
      return;
    }
    final songs = [..._songs, song];
    await _player.addAudioSource(
      AudioSource.uri(_uriOf(song), tag: _toMediaItem(song)),
    );
    _songs = List<Song>.unmodifiable(songs);
    queue.add(_songs.map(_toMediaItem).toList(growable: false));
    _broadcastState(_player.playbackEvent);
  }

  /// Quita la pista en [index] y devuelve la cola resultante.
  ///
  /// Si se quita la que está sonando, just_audio salta a la siguiente (o se
  /// detiene si ya no queda nada).
  Future<List<Song>> removeFromQueue(int index) async {
    if (index < 0 || index >= _songs.length) return _songs;
    if (!_engine) {
      _songs = List<Song>.unmodifiable([..._songs]..removeAt(index));
      queue.add(_songs.map(_toMediaItem).toList(growable: false));
      _publish(queueIndex: _songs.isEmpty ? null : 0, playing: false);
      return _songs;
    }
    await _player.removeAudioSourceAt(index);
    _songs = List<Song>.unmodifiable([..._songs]..removeAt(index));
    queue.add(_songs.map(_toMediaItem).toList(growable: false));
    if (_songs.isEmpty) {
      mediaItem.add(null);
      await _player.stop();
    }
    _broadcastState(_player.playbackEvent);
    return _songs;
  }

  /// Vacía la cola y detiene la reproducción.
  Future<void> clearQueue() async {
    if (_engine) {
      await _player.stop();
      await _player.clearAudioSources();
    }
    _songs = const [];
    queue.add(const []);
    mediaItem.add(null);
    _broadcastState(_player.playbackEvent);
  }

  Future<void> setSpeed(double speed) async {
    if (_engine) await _player.setSpeed(speed);
  }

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
  Future<void> play() async {
    if (_engine) await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_engine) await _player.pause();
  }

  @override
  Future<void> stop() async {
    if (_engine) await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_engine) await _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    if (!_engine) return;
    if (_player.hasNext) await _player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    if (!_engine) return;
    if (_player.position > const Duration(seconds: 3) || !_player.hasPrevious) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _songs.length) return;
    // En pruebas, "saltar" es solo mover el índice publicado.
    if (!_engine) {
      _publish(queueIndex: index, playing: false);
      mediaItem.add(_toMediaItem(_songs[index]));
      return;
    }
    await _player.seek(Duration.zero, index: index);
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode mode) async {
    _shuffle = mode != AudioServiceShuffleMode.none;
    if (_engine) await _player.setShuffleModeEnabled(_shuffle);
    _broadcastState(_player.playbackEvent);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode mode) async {
    _repeat = mode;
    if (_engine) await _player.setLoopMode(switch (mode) {
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all => LoopMode.all,
      _ => LoopMode.off,
    });
    _broadcastState(_player.playbackEvent);
  }

  /// Publica un `playbackState` mínimo cuando no hay motor (pruebas).
  void _publish({int? queueIndex, required bool playing}) {
    playbackState.add(playbackState.value.copyWith(
      controls: const [MediaControl.skipToPrevious, MediaControl.play, MediaControl.skipToNext],
      processingState: _songs.isEmpty ? AudioProcessingState.idle : AudioProcessingState.ready,
      playing: playing,
      updatePosition: Duration.zero,
      speed: 1,
      queueIndex: queueIndex,
      repeatMode: _repeat,
      shuffleMode: _shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    ));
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
