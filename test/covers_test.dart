import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:audixa_player/data/song.dart';
import 'package:audixa_player/services/covers.dart';
import 'package:audixa_player/services/local_store.dart';

const _song = Song(
  id: 1,
  title: 'Blue Note',
  artist: 'Jazz Collective',
  uri: 'file:///1.mp3',
);

/// Almacén en memoria para no abrir Hive en las pruebas.
class _MemoryStore extends LocalStore {
  final _covers = <String, String>{};

  @override
  Map<String, String> readCovers() => _covers;

  @override
  Future<void> writeCoverPath(String key, String path) async {
    _covers[key] = path;
  }
}

/// Carpeta temporal para las carátulas descargadas en cada prueba.
Future<Directory> _tempCoversDir() => Directory.systemTemp.createTemp('audixa_covers');

void main() {
  group('coverKeyOf', () {
    test('ignora mayúsculas y espacios sobrantes', () {
      expect(
        coverKeyOf(const Song(id: 1, title: '  Blue  Note ', artist: 'Jazz Collective', uri: 'a')),
        coverKeyOf(const Song(id: 2, title: 'blue note', artist: 'jazz collective', uri: 'b')),
      );
    });
  });

  group('CoverService', () {
    test('busca por título y artista y descarga la imagen del elemento', () async {
      final queries = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('advancedsearch.php')) {
          // La query viaja codificada en la URL: se guarda ya decodificada.
          queries.add(request.url.queryParameters['q'] ?? url);
          return http.Response(
            jsonEncode({
              'response': {
                'numFound': 1,
                'docs': [
                  {'identifier': 'album-jazz'},
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (url == 'https://archive.org/services/img/album-jazz') {
          return http.ResponseBytes(List<int>.filled(2048, 7), 200);
        }
        return http.Response('no encontrado', 404);
      });
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final store = _MemoryStore();
      final service = CoverService(store, client: client, directory: () async => dir);

      final file = await service.coverFor(_song);

      expect(file, isNotNull);
      expect(await file!.exists(), isTrue);
      expect(file.path, endsWith('.jpg'));
      expect(queries, hasLength(1));
      expect(queries.single, contains('title:("Blue Note")'));
      expect(queries.single, contains('creator:("Jazz Collective")'));
      expect(store.readCoverPath(coverKeyOf(_song)), file.path);
    });

    test('si la carátula ya está en disco no se toca la red', () async {
      // Primera descarga con un cliente cualquiera.
      final warmStore = _MemoryStore();
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final warm = CoverService(
        warmStore,
        client: MockClient((request) async {
          if (request.url.toString().contains('advancedsearch.php')) {
            return http.Response(
              jsonEncode({'response': {'docs': [{'identifier': 'x'}]}}),
              200,
            );
          }
          return http.ResponseBytes(List<int>.filled(2048, 3), 200);
        }),
        directory: () async => dir,
      );
      final downloaded = await warm.coverFor(_song);
      expect(downloaded, isNotNull);

      // Segunda llamada con un cliente que cuenta: debe salir de la caché.
      var calls = 0;
      final counting = MockClient((_) async {
        calls++;
        return http.Response('', 404);
      });
      final service = CoverService(warmStore, client: counting, directory: () async => dir);

      expect(await service.coverFor(_song), isNotNull);
      expect(calls, 0);
    });

    test('sin coincidencias devuelve null y lo recuerda como "sin carátula"', () async {
      final client = MockClient((request) async {
        if (request.url.toString().contains('advancedsearch.php')) {
          return http.Response(
            jsonEncode({
              'response': {'numFound': 0, 'docs': <Object>[]},
            }),
            200,
          );
        }
        return http.Response('', 404);
      });
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final store = _MemoryStore();
      final service = CoverService(store, client: client, directory: () async => dir);

      expect(await service.coverFor(_song), isNull);
      expect(store.readCoverPath(coverKeyOf(_song)), '');
    });

    test('un error de red no lanza: devuelve null y no guarda nada', () async {
      final client = MockClient((_) async => throw Exception('sin red'));
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final store = _MemoryStore();
      final service = CoverService(store, client: client, directory: () async => dir);

      expect(await service.coverFor(_song), isNull);
      expect(store.readCovers(), isEmpty);
    });

    test('un HTTP 500 no se cachea como "sin carátula" (se reintenta)', () async {
      final client = MockClient((_) async => http.Response('busy', 500));
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final store = _MemoryStore();
      final service = CoverService(store, client: client, directory: () async => dir);

      expect(await service.coverFor(_song), isNull);
      expect(store.readCovers(), isEmpty, reason: 'un 500 es transitorio, no negativo');
    });

    test('una imagen diminuta (error disfrazado de 200) se descarta', () async {
      final client = MockClient((request) async {
        if (request.url.toString().contains('advancedsearch.php')) {
          return http.Response(
            jsonEncode({'response': {'docs': [{'identifier': 'x'}]}}),
            200,
          );
        }
        return http.ResponseBytes(List<int>.filled(20, 1), 200);
      });
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final store = _MemoryStore();
      final service = CoverService(store, client: client, directory: () async => dir);

      expect(await service.coverFor(_song), isNull);
    });

    test('dos peticiones de la misma canción comparten una sola descarga', () async {
      var searches = 0;
      final client = MockClient((request) async {
        if (request.url.toString().contains('advancedsearch.php')) {
          searches++;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return http.Response(
            jsonEncode({'response': {'docs': [{'identifier': 'x'}]}}),
            200,
          );
        }
        return http.ResponseBytes(List<int>.filled(2048, 9), 200);
      });
      final dir = await _tempCoversDir();
      addTearDown(() => dir.delete(recursive: true));
      final store = _MemoryStore();
      final service = CoverService(store, client: client, directory: () async => dir);

      final results = await Future.wait([
        service.coverFor(_song),
        service.coverFor(_song),
      ]);

      expect(searches, 1);
      expect(results.first, isNotNull);
      expect(results.last, isNotNull);
    });
  });
}
