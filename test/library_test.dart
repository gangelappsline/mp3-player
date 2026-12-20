import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_audio_query/on_audio_query.dart';

import 'package:audixa_player/data/song.dart';
import 'package:audixa_player/services/library.dart';
import 'package:audixa_player/services/local_store.dart';

/// Consulta falsa de MediaStore: devuelve las filas que se le den.
class _FakeQuery extends OnAudioQuery {
  _FakeQuery(this.rows);

  final List<SongModel> rows;

  @override
  Future<List<SongModel>> querySongs({
    SongSortType? sortType,
    OrderType? orderType,
    UriType? uriType,
    bool? ignoreCase,
    String? path,
  }) async => rows;
}

/// Fila mínima de MediaStore con la ruta (`_data`) que se indique.
SongModel _row({required int id, required String data, String? uri}) =>
    SongModel(<String, dynamic>{
      '_id': id,
      '_data': data,
      if (uri != null) '_uri': uri,
      'title': 'Tema $id',
      'artist': 'Artista',
      'album': 'Album',
      'duration': 180000,
    });

/// Almacén en memoria para no abrir Hive en las pruebas.
class _MemoryStore extends LocalStore {
  final _songs = <Song>[];

  @override
  List<Song> readCachedSongs() => _songs;

  @override
  Future<void> writeCachedSongs(List<Song> songs) async {
    _songs
      ..clear()
      ..addAll(songs);
  }

  @override
  List<Song> readDownloadedSongs() => const [];
}

/// Servicio falso: permiso concedido y escaneo prefijado (ya como [Song]).
class _FakeLibraryService extends LibraryService {
  _FakeLibraryService(LocalStore store, this.rows)
      : super(store, query: _FakeQuery(const []));

  final List<Song> rows;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<List<Song>> scan() async => rows;
}

void main() {
  group('isWhatsAppPath', () {
    test('detecta las carpetas típicas de WhatsApp', () {
      expect(
        isWhatsAppPath('/storage/emulated/0/WhatsApp/Media/WhatsApp Audio/abc.opus'),
        isTrue,
      );
      expect(
        isWhatsAppPath(
          '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Voice Notes/x.ogg',
        ),
        isTrue,
      );
      expect(
        isWhatsAppPath(
          '/sdcard/Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Audio/y.mp3',
        ),
        isTrue,
      );
      expect(
        isWhatsAppPath(r'\storage\emulated\0\WhatsApp\Media\WhatsApp Audio\z.opus'),
        isTrue,
      );
    });

    test('no descarta música normal ni URIs de contenido', () {
      expect(isWhatsAppPath('/storage/emulated/0/Music/rock.mp3'), isFalse);
      expect(isWhatsAppPath('/storage/emulated/0/Download/tema.mp3'), isFalse);
      expect(isWhatsAppPath('content://media/external/audio/media/123'), isFalse);
      expect(isWhatsAppPath(''), isFalse);
    });
  });

  group('LibraryService.scan', () {
    test('ignora los audios dentro de carpetas de WhatsApp y limpia el caché', () async {
      final query = _FakeQuery([
        _row(id: 1, data: '/storage/emulated/0/Music/una.mp3', uri: 'content://media/1'),
        _row(id: 2, data: '/storage/emulated/0/WhatsApp/Media/WhatsApp Audio/nota.opus', uri: 'content://media/2'),
        _row(
          id: 3,
          data: '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Audio/reenviado.ogg',
          uri: 'content://media/3',
        ),
        _row(id: 4, data: '/storage/emulated/0/Download/dos.mp3', uri: 'content://media/4'),
      ]);
      final store = _MemoryStore();
      final service = LibraryService(store, query: query);

      final songs = await service.scan();

      expect(songs.map((s) => s.id), [1, 4]);
      // El caché que se guarda también queda sin canciones de WhatsApp.
      expect(store.readCachedSongs().map((s) => s.id), [1, 4]);
    });
  });

  group('LibraryController', () {
    test('el estado nunca muestra canciones dentro de carpetas de WhatsApp', () async {
      final store = _MemoryStore();
      const whatsapp = Song(
        id: 2,
        title: 'Nota de voz',
        uri: 'file:///storage/emulated/0/WhatsApp/Media/WhatsApp Audio/nota.opus',
      );
      const normal = Song(
        id: 1,
        title: 'Tema',
        uri: 'file:///storage/emulated/0/Music/tema.mp3',
      );
      final container = ProviderContainer(overrides: [
        localStoreProvider.overrideWithValue(store),
        libraryServiceProvider.overrideWithValue(
          _FakeLibraryService(store, const [whatsapp, normal]),
        ),
      ]);
      addTearDown(container.dispose);

      await container.read(libraryProvider.notifier).load();

      final state = container.read(libraryProvider);
      expect(state.status, LibraryStatus.ready);
      expect(state.songs.map((s) => s.id), [1]);
    });
  });
}
