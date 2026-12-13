import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:audixa_player/services/catalog.dart';

/// Respuestas mínimas de la API de Internet Archive, para no depender de la red.
MockClient _fakeArchive() {
  return MockClient((request) async {
    final url = request.url.toString();

    if (url.contains('advancedsearch.php')) {
      return http.Response(
        jsonEncode({
          'response': {
            'numFound': 2,
            'docs': [
              {'identifier': 'album-uno', 'title': 'Album Uno', 'creator': ['Artista A']},
              {'identifier': 'sin-audio', 'title': 'Solo imagen'},
            ],
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    if (url.contains('/metadata/album-uno')) {
      return http.Response(
        jsonEncode({
          'metadata': {
            'title': 'Album Uno',
            'creator': 'Artista A',
            'album': 'Recopilatorio',
            'licenseurl': 'https://creativecommons.org/licenses/by/4.0/',
          },
          'files': [
            {'name': 'portada.jpg', 'format': 'JPEG'},
            {'name': 'pista completa.ogg', 'format': 'Ogg Vorbis'},
            {'name': '01 - Tema.mp3', 'format': 'VBR MP3', 'length': '243.51€'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    if (url.contains('/metadata/sin-audio')) {
      return http.Response(
        jsonEncode({
          'metadata': {'title': 'Solo imagen'},
          'files': [
            {'name': 'foto.jpg', 'format': 'JPEG'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    return http.Response('{"error":"no encontrado"}', 404);
  });
}

void main() {
  group('ArchiveCatalog', () {
    test('busca, prefiere MP3 y arma la URL de descarga', () async {
      final catalog = ArchiveCatalog(client: _fakeArchive());
      final tracks = await catalog.search('jazz');

      expect(tracks, hasLength(1), reason: 'los elementos sin audio se descartan');

      final track = tracks.single;
      expect(track.id, 'ia:album-uno');
      expect(track.title, 'Album Uno');
      expect(track.creator, 'Artista A');
      expect(track.album, 'Recopilatorio');
      expect(track.license, 'CC by/4.0');
      expect(track.durationMs, 243510);
      expect(
        track.url,
        'https://archive.org/download/album-uno/01%20-%20Tema.mp3',
      );
      expect(track.pageUrl, 'https://archive.org/details/album-uno');
    });

    test('una búsqueda vacía no llama a la red', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return http.Response('{}', 200);
      });
      final catalog = ArchiveCatalog(client: client);

      expect(await catalog.search('   '), isEmpty);
      expect(calls, 0);
    });

    test('un error HTTP se convierte en mensaje para el usuario', () async {
      final catalog = ArchiveCatalog(
        client: MockClient((_) async => http.Response('boom', 500)),
      );

      await expectLater(
        catalog.search('jazz'),
        throwsA(isA<CatalogException>()),
      );
    });

    test('una respuesta que no es JSON no revienta la búsqueda', () async {
      final catalog = ArchiveCatalog(
        client: MockClient((_) async => http.Response('<html>', 200)),
      );

      await expectLater(
        catalog.search('jazz'),
        throwsA(isA<CatalogException>()),
      );
    });
  });

  group('parseo de metadatos', () {
    test('firstText acepta texto y listas', () {
      expect(firstText('Hola'), 'Hola');
      expect(firstText(['Uno', 'Dos']), 'Uno');
      expect(firstText(['', 'Dos']), 'Dos');
      expect(firstText('   '), isNull);
      expect(firstText(null), isNull);
      expect(firstText(const []), isNull);
    });

    test('durationMsOf entiende segundos, minutos y el sufijo €', () {
      expect(durationMsOf('243.51'), 243510);
      expect(durationMsOf('243.51€'), 243510);
      expect(durationMsOf('03:12'), 192000);
      expect(durationMsOf('1:02:03'), 3723000);
      expect(durationMsOf(90), 90000);
      expect(durationMsOf(null), 0);
      expect(durationMsOf('no-es-numero'), 0);
    });

    test('isPlayableFile solo acepta audio con extensión de audio', () {
      expect(isPlayableFile('a.mp3', 'VBR MP3'), isTrue);
      expect(isPlayableFile('a.ogg', 'Ogg Vorbis'), isTrue);
      expect(isPlayableFile('a.jpg', 'JPEG'), isFalse);
      // Algunos elementos publican "audio" en el formato sin extensión válida.
      expect(isPlayableFile('sin-extension', 'Audio'), isFalse);
    });

    test('normalizeLicense acorta las URLs de Creative Commons', () {
      expect(
        normalizeLicense(
          {'licenseurl': 'https://creativecommons.org/licenses/by-nc-sa/4.0/'},
          'otro',
        ),
        'CC by-nc-sa/4.0',
      );
      expect(
        normalizeLicense({'rights': 'Creative Commons'}, 'netlabels-x'),
        'Creative Commons',
      );
      expect(normalizeLicense(const {}, 'otro'), 'Dominio público / CC');
    });
  });

  group('CatalogTrack', () {
    test('serializa y restaura todos sus campos', () {
      const track = CatalogTrack(
        id: 'ia:1',
        title: 'Tema',
        creator: 'Artista',
        album: 'Album',
        license: 'CC BY',
        durationMs: 1000,
        url: 'https://example.com/a.mp3',
        pageUrl: 'https://example.com/1',
      );

      final copy = CatalogTrack.fromJson(track.toJson());

      expect(copy.id, track.id);
      expect(copy.title, track.title);
      expect(copy.creator, track.creator);
      expect(copy.album, track.album);
      expect(copy.license, track.license);
      expect(copy.durationMs, track.durationMs);
      expect(copy.url, track.url);
      expect(copy.pageUrl, track.pageUrl);
    });
  });
}
