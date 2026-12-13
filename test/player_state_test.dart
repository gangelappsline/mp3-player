import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audixa_player/data/song.dart';
import 'package:audixa_player/features/player/player_provider.dart';

const _songs = [
  Song(id: 1, title: 'Uno', uri: 'content://1'),
  Song(id: 2, title: 'Dos', uri: 'content://2'),
  Song(id: 3, title: 'Tres', uri: 'content://3'),
];

void main() {
  group('PlayerState', () {
    test('expone la pista actual de la cola', () {
      const state = PlayerState(queue: _songs, queueIndex: 1);

      expect(state.hasQueue, isTrue);
      expect(state.current?.title, 'Dos');
    });

    test('no hay pista actual con la cola vacía', () {
      const state = PlayerState();

      expect(state.hasQueue, isFalse);
      expect(state.current, isNull);
    });

    test('sabe cuándo puede saltar de pista', () {
      expect(
        const PlayerState(queue: _songs, queueIndex: 0).canSkipPrevious,
        isFalse,
      );
      expect(
        const PlayerState(queue: _songs, queueIndex: 0).canSkipNext,
        isTrue,
      );
      expect(
        const PlayerState(queue: _songs, queueIndex: 2).canSkipNext,
        isFalse,
      );
    });

    test('copyWith conserva los valores no indicados y limpia errores', () {
      const state = PlayerState(
        queue: _songs,
        playing: true,
        error: 'falló',
      );

      final paused = state.copyWith(playing: false);

      expect(paused.playing, isFalse);
      expect(paused.error, 'falló');
      expect(paused.copyWith(clearError: true).error, isNull);
    });

    test('normaliza un índice fuera de rango', () {
      const state = PlayerState(queue: _songs, queueIndex: 99);

      expect(state.current?.title, 'Tres');
    });

    test('detecta el modo de repetición', () {
      expect(
        const PlayerState(repeat: AudioServiceRepeatMode.one).repeat,
        AudioServiceRepeatMode.one,
      );
      expect(
        const PlayerState(repeat: AudioServiceRepeatMode.all).repeat,
        AudioServiceRepeatMode.all,
      );
    });
  });
}
