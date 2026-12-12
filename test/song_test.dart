import 'package:flutter_test/flutter_test.dart';
import 'package:sonata_player/core/format.dart';
import 'package:sonata_player/data/song.dart';

void main() {
  group('Song', () {
    test('sobrevive a guardar y leer la caché', () {
      const original = Song(
        id: 7,
        title: 'Luz',
        uri: 'content://media/external/audio/media/7',
        artist: 'Artista',
        album: 'Disco',
        durationMs: 123000,
        track: 2,
        dateAdded: 99,
      );

      final restored = Song.fromJson(original.toJson());

      expect(restored, original); // compara id + uri
      expect(restored.title, 'Luz');
      expect(restored.duration, const Duration(milliseconds: 123000));
    });

    test('usa valores neutros cuando faltan campos en la caché', () {
      final restored = Song.fromJson({'id': 1, 'uri': 'content://media/1'});

      expect(restored.title, 'Sin título');
      expect(restored.artist, 'Desconocido');
      expect(restored.durationMs, 0);
    });
  });

  group('formatDuration', () {
    test('muestra minutos y segundos con dos dígitos', () {
      expect(formatDuration(0), '0:00');
      expect(formatDuration(7000), '0:07');
      expect(formatDuration(187000), '3:07');
      expect(formatDuration(3600000), '60:00');
    });

    test('nunca muestra valores negativos', () {
      expect(formatDuration(-500), '0:00');
    });
  });
}
