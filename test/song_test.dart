import 'package:flutter_test/flutter_test.dart';
import 'package:sonata_player/features/library/domain/song.dart';

void main() {
  group('Song', () {
    test('serializa y restaura sus campos públicos', () {
      const original = Song(id: 7, title: 'Luz', uri: 'file:///music/luz.flac', artist: 'Artista', album: 'Disco', durationMs: 123000, track: 2, year: 2024, dateAdded: 99);
      final restored = Song.fromJson(original.toJson());
      expect(restored, original);
      expect(restored.extension, 'FLAC');
      expect(restored.duration.inMinutes, 2);
    });

    test('usa valores neutros para campos de cache ausentes', () {
      final restored = Song.fromJson({'id': 1, 'uri': 'content://media/1'});
      expect(restored.title, 'Sin título');
      expect(restored.artist, 'Desconocido');
      expect(restored.durationMs, 0);
    });
  });
}
