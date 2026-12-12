import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../features/library/domain/song.dart';

/// Motor aislado del UI: permanece vivo en segundo plano y publica estado a
/// notificación, lockscreen, Bluetooth y clientes compatibles con MediaSession.
class PlayerHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  PlayerHandler() {
    _player.playbackEventStream.listen(_broadcastState,
        onError: (Object error, StackTrace stack) {
      debugPrint('Audio playback error: $error');
    });
    _player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < _songs.length) {
        mediaItem.add(_toMediaItem(_songs[index]));
      }
    });
    _configureAudioSession();
  }

  final AudioPlayer _player = AudioPlayer(
    handleInterruptions: true,
    handleAudioSessionActivation: true,
  );
  List<Song> _songs = [];
  bool _shuffle = false;
  AudioServiceRepeatMode _repeat = AudioServiceRepeatMode.none;

  AudioPlayer get player => _player;

  Future<void> _configureAudioSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  MediaItem _toMediaItem(Song song) => MediaItem(
        id: song.uri,
        title: song.title,
        artist: song.artist,
        album: song.album,
        duration: song.duration,
        extras: {'songId': song.id},
      );

  Future<void> setQueueSongs(List<Song> songs, {int startAt = 0}) async {
    _songs = List<Song>.unmodifiable(songs);
    queue.add(_songs.map(_toMediaItem).toList(growable: false));
    if (_songs.isEmpty) {
      await _player.stop();
      mediaItem.add(null);
      return;
    }
    final safeIndex = startAt.clamp(0, _songs.length - 1);
    await _player.setAudioSources(
      _songs.map((song) {
        final parsed = Uri.parse(song.uri);
        final playableUri = parsed.hasScheme ? parsed : Uri.file(song.uri);
        return AudioSource.uri(playableUri, tag: _toMediaItem(song));
      }).toList(),
      initialIndex: safeIndex,
      initialPosition: Duration.zero,
      useLazyPreparation: true,
    );
    mediaItem.add(_toMediaItem(_songs[safeIndex]));
  }

  @override
  Future<void> play() async => _player.play();
  @override
  Future<void> pause() async => _player.pause();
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
    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else {
      await _player.seek(Duration.zero);
    }
  }
  @override
  Future<void> skipToQueueItem(int index) async {
    if (index >= 0 && index < _songs.length) await _player.seek(Duration.zero, index: index);
  }
  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode mode) async {
    _shuffle = mode != AudioServiceShuffleMode.none;
    await _player.setShuffleModeEnabled(_shuffle);
    await _player.setShuffleOrder(_shuffle ? DefaultShuffleOrder() : LinearShuffleOrder());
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

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    final controls = <MediaControl>[
      MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
      MediaControl.stop,
    ];
    playbackState.add(playbackState.value.copyWith(
      controls: controls,
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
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
      queueIndex: event.currentIndex,
      repeatMode: _repeat,
      shuffleMode: _shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    ));
  }
}
