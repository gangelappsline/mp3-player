import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import '../data/song.dart';

/// Acceso a los datos guardados en el dispositivo.
///
/// Todo lo que persiste la app pasa por esta clase para que exista un único
/// lugar donde revisar claves y formatos:
///
/// * `library/songs`  → última biblioteca escaneada (lo escribe [LibraryService])
/// * `library/favorites` → ids de [Song] favoritos
/// * `library/playlists` → `[{ 'name': String, 'ids': [int] }]`
/// * `library/downloads` → historial de descargas del catálogo (más reciente primero)
/// * `library/downloaded_songs` → canciones descargadas, para que aparezcan en
///   la biblioteca sin depender de que MediaStore las indexe
/// * `library/covers` → `{ claveCarátula: ruta del archivo }` (cadena vacía =
///   "sin carátula", para no volver a buscarla)
/// * `equalizer` → `{ 'enabled': bool, 'preset': String, 'gains': [double] }`
///
/// Las claves se versionan cambiando el prefijo de la caja (`library`, `equalizer`)
/// si algún día el formato necesita migración.
class LocalStore {
  const LocalStore();

  static const libraryBox = 'library';
  static const equalizerBox = 'equalizer';

  Box<dynamic> get _library => Hive.box<dynamic>(libraryBox);
  Box<dynamic> get _equalizer => Hive.box<dynamic>(equalizerBox);

  // ---- Biblioteca -----------------------------------------------------------

  List<Song> readCachedSongs() {
    final raw = _library.get('songs');
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(Song.fromJson)
        .where((song) => song.uri.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> writeCachedSongs(List<Song> songs) =>
      _library.put('songs', songs.map((s) => s.toJson()).toList());

  // ---- Favoritos ------------------------------------------------------------

  Set<int> readFavoriteIds() =>
      (_library.get('favorites') as List?)?.whereType<num>().map((n) => n.toInt()).toSet() ?? <int>{};

  Future<void> writeFavoriteIds(Set<int> ids) =>
      _library.put('favorites', ids.toList());

  // ---- Listas ---------------------------------------------------------------

  List<Playlist> readPlaylists() {
    final raw = _library.get('playlists');
    if (raw is! List) return const [];
    return raw.whereType<Map>().map(Playlist.fromJson).toList(growable: false);
  }

  Future<void> writePlaylists(List<Playlist> playlists) =>
      _library.put('playlists', playlists.map((p) => p.toJson()).toList());

  // ---- Descargas del catálogo ----------------------------------------------

  /// Historial de descargas: mapas de `CatalogTrack.toJson()` más `status`/`at`.
  /// Se guardan como datos planos para que el almacén no dependa del catálogo.
  List<Map<dynamic, dynamic>> readDownloads() {
    final raw = _library.get('downloads');
    if (raw is! List) return const [];
    return raw.whereType<Map>().toList(growable: false);
  }

  Future<void> writeDownloads(List<Map<dynamic, dynamic>> entries) =>
      _library.put('downloads', entries);

  /// Canciones que descargó la app (las guarda `DownloadsController`).
  ///
  /// No viven en MediaStore: se guardan aquí para que la biblioteca las muestre
  /// al instante y sigan ahí tras reiniciar.
  List<Song> readDownloadedSongs() {
    final raw = _library.get('downloaded_songs');
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(Song.fromJson)
        .where((song) => song.uri.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> writeDownloadedSongs(List<Song> songs) =>
      _library.put('downloaded_songs', songs.map((s) => s.toJson()).toList());

  // ---- Carátulas descargadas -------------------------------------------------

  /// Rutas de las carátulas bajadas del catálogo: `{ claveCarátula: ruta }`.
  ///
  /// Una cadena vacía significa «ya se buscó y no hay carátula», para no
  /// repetir la búsqueda cada vez que la fila vuelve a pintarse.
  Map<String, String> readCovers() {
    final raw = _library.get('covers');
    // Ojo: no puede ser `const {}` porque `writeCoverPath` lo amplía.
    if (raw is! Map) return <String, String>{};
    final covers = <String, String>{};
    for (final entry in raw.entries) {
      if (entry.key is String && entry.value is String) {
        covers[entry.key as String] = entry.value as String;
      }
    }
    return covers;
  }

  /// Ruta guardada de la carátula [key]; `''` si se descartó, `null` si nunca
  /// se buscó.
  String? readCoverPath(String key) => readCovers()[key];

  /// Guarda dónde quedó (o que no hay) la carátula [key].
  Future<void> writeCoverPath(String key, String path) async {
    final covers = readCovers()..[key] = path;
    await _library.put('covers', covers);
  }

  // ---- Ecualizador ----------------------------------------------------------

  EqualizerSettings readEqualizer() {
    final gains = _equalizer.get('gains');
    return EqualizerSettings(
      enabled: _equalizer.get('enabled') as bool? ?? false,
      preset: _equalizer.get('preset') as String? ?? 'Normal',
      gains: gains is List
          ? gains.whereType<num>().map((n) => n.toDouble()).toList(growable: false)
          : EqualizerSettings.flatGains,
    );
  }

  Future<void> writeEqualizer(EqualizerSettings value) async {
    await _equalizer.put('enabled', value.enabled);
    await _equalizer.put('preset', value.preset);
    await _equalizer.put('gains', value.gains);
  }
}

/// Una lista de reproducción local. Solo guarda ids: los títulos se resuelven
/// contra la biblioteca actual, así el caché nunca queda desactualizado.
class Playlist {
  const Playlist({required this.name, this.songIds = const []});

  final String name;
  final List<int> songIds;

  Playlist copyWith({String? name, List<int>? songIds}) =>
      Playlist(name: name ?? this.name, songIds: songIds ?? this.songIds);

  Map<String, Object?> toJson() => {'name': name, 'ids': songIds};

  factory Playlist.fromJson(Map<dynamic, dynamic> json) => Playlist(
        name: json['name'] as String? ?? 'Lista',
        songIds: (json['ids'] as List?)
                ?.whereType<num>()
                .map((n) => n.toInt())
                .toList() ??
            const [],
      );
}

/// Estado del ecualizador: 10 bandas de 31 Hz a 16 kHz.
class EqualizerSettings {
  const EqualizerSettings({
    this.enabled = false,
    this.preset = 'Normal',
    this.gains = flatGains,
  });

  final bool enabled;
  final String preset;

  /// Ganancia en dB por banda, de 31 Hz a 16 kHz.
  final List<double> gains;

  static const bandLabels = [
    '31 Hz', '62 Hz', '125 Hz', '250 Hz', '500 Hz',
    '1 kHz', '2 kHz', '4 kHz', '8 kHz', '16 kHz',
  ];

  static const flatGains = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];

  static const presets = <String, List<double>>{
    'Normal': [1, 1, 0, 0, 0, 0, 1, 1, 1, 1],
    'Clásico': [3, 2, 1, 0, -1, -1, 0, 1, 2, 3],
    'Dance': [4, 3, 1, 0, 0, -2, -1, 1, 3, 4],
    'Flat': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'Heavy Metal': [4, 3, 1, 0, -1, 1, 3, 4, 2, 1],
    'Hip-Hop': [4, 3, 0, 2, -1, 1, 0, 1, 3, 3],
    'Jazz': [3, 2, 1, 1, -1, -1, 0, 1, 2, 3],
    'Pop': [-1, 0, 1, 2, 3, 2, 0, -1, -1, 0],
    'Rock': [3, 2, -1, -2, 1, 2, 3, 3, 2, 2],
  };

  EqualizerSettings copyWith({bool? enabled, String? preset, List<double>? gains}) =>
      EqualizerSettings(
        enabled: enabled ?? this.enabled,
        preset: preset ?? this.preset,
        gains: gains ?? this.gains,
      );
}

/// Se sobreescribe en `main()`; las pruebas pueden pasar un [LocalStore] falso
/// sobre una caja Hive temporal.
final localStoreProvider = Provider<LocalStore>((ref) => const LocalStore());
