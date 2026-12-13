import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audixa_player/core/audio_handler.dart';
import 'package:audixa_player/data/song.dart';
import 'package:audixa_player/features/player/player_provider.dart';

/// Doble del motor de audio: guarda la cola en memoria y registra las llamadas.
///
/// Extiende [AudixaAudioHandler] porque el provider pide ese tipo, pero no toca
/// `just_audio` ni `audio_session` (los métodos que usa la UI se sobreescriben).
class FakeAudioHandler extends AudixaAudioHandler {
  FakeAudioHandler() : super(enableAudioEngine: false);

  final List<List<Song>> sets = [];
  final List<Song> added = [];
  final List<int> removed = [];
  int clearCalls = 0;
  bool playing = false;

  @override
  List<Song> get songs => _queue;
  List<Song> _queue = const [];

  @override
  Future<void> setQueue(List<Song> songs, {int startIndex = 0}) async {
    sets.add(songs);
    _queue = List<Song>.of(songs);
    queue.add(songs.map(_item).toList());
  }

  @override
  Future<void> addToQueue(Song song) async {
    added.add(song);
    _queue = [..._queue, song];
    queue.add(_queue.map(_item).toList());
  }

  @override
  Future<List<Song>> removeFromQueue(int index) async {
    removed.add(index);
    _queue = List<Song>.of(_queue)..removeAt(index);
    queue.add(_queue.map(_item).toList());
    return _queue;
  }

  @override
  Future<void> clearQueue() async {
    clearCalls++;
    _queue = const [];
    queue.add(const []);
  }

  @override
  Future<void> play() async {
    playing = true;
    // El estado publicado es lo que la UI usa para pintar el botón.
    await super.play();
  }

  @override
  Future<void> pause() async {
    playing = false;
    await super.pause();
  }

  MediaItem _item(Song song) => MediaItem(id: song.uri, title: song.title);
}

class _Harness {
  _Harness(this.handler) {
    container = ProviderContainer(
      overrides: [audioHandlerProvider.overrideWithValue(handler)],
    );
  }

  final FakeAudioHandler handler;
  late final ProviderContainer container;

  PlayerController get player => container.read(playerProvider.notifier);
  PlayerState get state => container.read(playerProvider);

  void dispose() => container.dispose();
}

const _songs = [
  Song(id: 1, title: 'Uno', uri: 'file:///1.mp3', durationMs: 1000),
  Song(id: 2, title: 'Dos', uri: 'file:///2.mp3', durationMs: 1000),
  Song(id: 3, title: 'Tres', uri: 'file:///3.mp3', durationMs: 1000),
];

void main() {
  test('agregar a la cola sin reproducción la prepara y suena', () async {
    final harness = _Harness(FakeAudioHandler());
    addTearDown(harness.dispose);

    await harness.player.enqueue(_songs.first);

    expect(harness.handler.sets, hasLength(1), reason: 'la cola se prepara');
    expect(harness.handler.playing, isTrue);
    expect(harness.state.queue.map((s) => s.title), ['Uno']);
  });

  test('agregar con música sonando no corta la pista actual', () async {
    final harness = _Harness(FakeAudioHandler());
    addTearDown(harness.dispose);

    await harness.player.playQueue(_songs, startIndex: 1);
    expect(harness.state.current?.title, 'Dos');

    await harness.player.enqueue(const Song(id: 9, title: 'Nueva', uri: 'f://9'));

    expect(harness.handler.sets, hasLength(1), reason: 'no se recarga la cola');
    expect(harness.handler.added.single.title, 'Nueva');
    expect(harness.state.queue.map((s) => s.title), ['Uno', 'Dos', 'Tres', 'Nueva']);
    expect(harness.state.current?.title, 'Dos', reason: 'sigue sonando la misma');
  });

  test('enqueueAll conserva el orden y encola todo', () async {
    final harness = _Harness(FakeAudioHandler());
    addTearDown(harness.dispose);

    await harness.player.playQueue([_songs.first]);
    await harness.player.enqueueAll(_songs.sublist(1));

    expect(harness.handler.added.map((s) => s.title), ['Dos', 'Tres']);
    expect(harness.state.queue.map((s) => s.title), ['Uno', 'Dos', 'Tres']);
  });

  test('quitar de la cola deja fuera solo esa pista', () async {
    final harness = _Harness(FakeAudioHandler());
    addTearDown(harness.dispose);

    await harness.player.playQueue(_songs);
    await harness.player.removeFromQueue(1);

    expect(harness.handler.removed, [1]);
    expect(harness.state.queue.map((s) => s.title), ['Uno', 'Tres']);
  });

  test('quitar un índice inexistente no llama al motor', () async {
    final harness = _Harness(FakeAudioHandler());
    addTearDown(harness.dispose);

    await harness.player.playQueue(_songs);
    await harness.player.removeFromQueue(99);

    expect(harness.handler.removed, isEmpty);
    expect(harness.state.queue, hasLength(3));
  });

  test('vaciar la cola deja el estado limpio', () async {
    final harness = _Harness(FakeAudioHandler());
    addTearDown(harness.dispose);

    await harness.player.playQueue(_songs);
    await harness.player.clearQueue();

    expect(harness.handler.clearCalls, 1);
    expect(harness.state.queue, isEmpty);
    expect(harness.state.playing, isFalse);
  });

  test('un fallo del motor se publica como error y no rompe la UI', () async {
    final handler = _FailingHandler();
    final harness = _Harness(handler);
    addTearDown(harness.dispose);

    await harness.player.playQueue([_songs.first]);
    await harness.player.enqueue(_songs[1]);

    expect(harness.state.error, isNotNull);
    // La UI ya había añadido la pista; el siguiente evento la resincroniza.
    expect(harness.state.queue, isNotEmpty);
  });
}

class _FailingHandler extends FakeAudioHandler {
  @override
  Future<void> addToQueue(Song song) async => throw StateError('sin permiso');
}
