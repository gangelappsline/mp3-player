import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audixa_player/core/strings.dart';
import 'package:audixa_player/data/song.dart';
import 'package:audixa_player/features/player/now_playing_page.dart';
import 'package:audixa_player/features/player/player_provider.dart';
import 'package:audixa_player/services/covers.dart';
import 'package:audixa_player/services/local_store.dart';
import 'package:audixa_player/services/playlists.dart';
import 'package:audixa_player/widgets/song_actions_sheet.dart';
import 'package:audixa_player/widgets/song_tile.dart';

import 'queue_test.dart' show FakeAudioHandler;

const _song = Song(
  id: 7,
  title: 'Midnight Study',
  artist: 'Lo-Fi Archive',
  album: 'Sesiones',
  uri: 'file:///7.mp3',
  durationMs: 200000,
);

const _other = Song(
  id: 8,
  title: 'Blue Note',
  artist: 'Jazz Collective',
  uri: 'file:///8.mp3',
  durationMs: 180000,
);

/// Contenedor con el motor falso y una biblioteca en memoria.
Future<ProviderContainer> _container({List<Song> queue = const [_song]}) async {
  final handler = FakeAudioHandler();
  final container = ProviderContainer(overrides: [
    audioHandlerProvider.overrideWithValue(handler),
    localStoreProvider.overrideWithValue(_FakeStore()),
    // Sin red en las pruebas: las carátulas llegan como "sin carátula".
    songCoverProvider.overrideWith((ref, song) async => null),
  ]);
  addTearDown(container.dispose);
  // `playQueue` usa el handler falso: no toca just_audio ni Android.
  if (queue.isNotEmpty) {
    await container.read(playerProvider.notifier).playQueue(queue);
  }
  return container;
}

Widget _app(ProviderContainer container, Widget child) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets('NowPlayingPage pinta la carátula animada y su cola',
      (tester) async {
    final container = await _container();

    await tester.pumpWidget(_app(container, const NowPlayingPage()));
    await tester.pump();

    // La carátula animada (los 5 efectos) y el carrusel están montados.
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('Midnight Study'), findsWidgets);
    expect(find.text('Lo-Fi Archive · Sesiones'), findsOneWidget);

    // El botón de efectos de la barra superior abre la hoja.
    await tester.tap(find.byTooltip('Efectos visuales'));
    await tester.pumpAndSettle();
    expect(find.text('Vinilo'), findsOneWidget);
    expect(find.text('Ecualizador'), findsOneWidget);

    // Cerrar la hoja y abrir la cola.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cola'));
    await tester.pumpAndSettle();
    expect(find.text('Midnight Study'), findsWidgets);
  });

  testWidgets('la hoja de acciones encola una canción', (tester) async {
    final container = await _container();
    final handler = container.read(audioHandlerProvider) as FakeAudioHandler;

    await tester.pumpWidget(_app(
      container,
      Scaffold(
        body: Builder(
          builder: (context) => Consumer(
            builder: (context, ref, _) => SongTile(
              song: _other,
              onTap: () {},
              onLongPress: () => showSongActions(context, ref, _other),
            ),
          ),
        ),
      ),
    ));

    await tester.longPress(find.byType(SongTile));
    await tester.pumpAndSettle();

    expect(find.text('Agregar a la cola de reproducción'), findsOneWidget);
    expect(find.text('Añadir a favoritos'), findsOneWidget);
    expect(find.text('Agregar a lista'), findsOneWidget);

    await tester.tap(find.text('Agregar a la cola de reproducción'));
    await tester.pumpAndSettle();

    expect(handler.added.map((s) => s.title), ['Blue Note']);
    // Y el aviso aparece sobre la app (no sobre la hoja que se cerró).
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('agregar a una lista nueva desde la hoja', (tester) async {
    final container = await _container();

    await tester.pumpWidget(_app(
      container,
      Scaffold(
        body: Builder(
          builder: (context) => Consumer(
            builder: (context, ref, _) => SongTile(
              song: _song,
              onTap: () {},
              onLongPress: () => showSongActions(context, ref, _song),
            ),
          ),
        ),
      ),
    ));

    await tester.longPress(find.byType(SongTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar a lista'));
    await tester.pumpAndSettle();

    // Sin listas, ofrece crear una.
    await tester.tap(find.text('Nueva lista').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Favoritas');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final playlists = container.read(playlistsProvider);
    expect(playlists.single.name, 'Favoritas');
    expect(playlists.single.songIds, [_song.id]);
  });
}

/// Almacén en memoria: evita abrir Hive en las pruebas de widgets.
///
/// Se **extiende** `LocalStore` (en vez de implementarlo) para no tener que
/// replicar sus getters privados de Hive; solo se sobreescriben los métodos que
/// usan estas pantallas.
class _FakeStore extends LocalStore {
  final _favorites = <int>{};
  final _playlists = <Playlist>[];
  final _downloads = <Map<dynamic, dynamic>>[];
  final _downloaded = <Song>[];
  final _songs = <Song>[];

  @override
  Set<int> readFavoriteIds() => _favorites;

  @override
  Future<void> writeFavoriteIds(Set<int> ids) async {
    _favorites
      ..clear()
      ..addAll(ids);
  }

  @override
  List<Playlist> readPlaylists() => _playlists;

  @override
  Future<void> writePlaylists(List<Playlist> playlists) async {
    _playlists
      ..clear()
      ..addAll(playlists);
  }

  @override
  List<Map<dynamic, dynamic>> readDownloads() => _downloads;

  @override
  Future<void> writeDownloads(List<Map<dynamic, dynamic>> entries) async {
    _downloads
      ..clear()
      ..addAll(entries);
  }

  @override
  List<Song> readDownloadedSongs() => _downloaded;

  @override
  Future<void> writeDownloadedSongs(List<Song> songs) async {
    _downloaded
      ..clear()
      ..addAll(songs);
  }

  @override
  List<Song> readCachedSongs() => _songs;

  @override
  Future<void> writeCachedSongs(List<Song> songs) async {
    _songs
      ..clear()
      ..addAll(songs);
  }

}
