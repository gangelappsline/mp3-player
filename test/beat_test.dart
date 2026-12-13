import 'package:flutter_test/flutter_test.dart';
import 'package:audixa_player/features/player/beat.dart';
import 'package:audixa_player/features/player/live_cover.dart';

void main() {
  group('Beat', () {
    test('el golpe está al inicio de cada pulso', () {
      // 120 BPM → un golpe cada 0,5 s.
      final atStart = Beat.at(const Duration(milliseconds: 500), bpm: 120);
      final nearEnd = Beat.at(const Duration(milliseconds: 990), bpm: 120);

      expect(atStart.phase, closeTo(0, .001));
      expect(atStart.energy, greaterThan(.9));
      expect(nearEnd.energy, lessThan(.1));
    });

    test('la energía decae entre golpes', () {
      final energies = [
        for (var ms = 0; ms <= 480; ms += 120)
          Beat.at(Duration(milliseconds: ms), bpm: 125).energy,
      ];

      for (var i = 1; i < energies.length; i++) {
        expect(energies[i], lessThanOrEqualTo(energies[i - 1]));
      }
    });

    test('un BPM inválido no produce NaN', () {
      for (final bpm in [0, -10, double.nan, double.infinity]) {
        final beat = Beat.at(const Duration(seconds: 3), bpm: bpm);
        expect(beat.energy, 0);
        expect(beat.phase.isNaN, isFalse);
      }
    });

    test('breath va de 0 a 1 sin saltos', () {
      for (var i = 0; i < 10; i++) {
        final beat = Beat.at(Duration(milliseconds: i * 50), bpm: 120);
        expect(beat.breath, inInclusiveRange(0, 1));
      }
    });
  });

  group('SongShape', () {
    test('es estable para la misma canción', () {
      final a = SongShape.forSong(42);
      final b = SongShape.forSong(42);

      expect(a.bpm, b.bpm);
      expect(a.offsets, b.offsets);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('canciones distintas dibujan patrones distintos', () {
      final a = SongShape.forSong(1);
      final b = SongShape.forSong(2);

      expect(a.bpm, isNot(b.bpm));
      expect(a.offsets, isNot(b.offsets));
    });

    test('el tempo visual está en un rango musical', () {
      for (var id = 0; id < 200; id++) {
        expect(SongShape.forSong(id).bpm, inInclusiveRange(84, 132));
      }
    });

    test('las alturas siempre están dentro del lienzo', () {
      final shape = SongShape.forSong(7);
      for (var i = 0; i < shape.bars; i++) {
        for (final energy in [0.0, .5, 1.0]) {
          final h = shape.barHeight(i, time: 3.7, energy: energy);
          expect(h, inInclusiveRange(0, 1));
        }
      }
    });

    test('un golpe hace crecer la barra', () {
      final shape = SongShape.forSong(11);
      var grew = 0;
      for (var i = 0; i < shape.bars; i++) {
        final quiet = shape.barHeight(i, time: 1.2, energy: 0);
        final hit = shape.barHeight(i, time: 1.2, energy: 1);
        if (hit > quiet) grew++;
      }
      expect(grew, shape.bars);
    });
  });

  test('los efectos conservan su orden y tienen etiqueta', () {
    expect(LiveStyle.values, hasLength(5));
    expect(LiveStyle.vinyl.index, 0);
    expect(LiveStyle.values.map((s) => s.index), [0, 1, 2, 3, 4]);
  });
}
