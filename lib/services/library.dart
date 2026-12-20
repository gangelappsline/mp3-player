import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/song.dart';
import 'local_store.dart';
import 'settings.dart';

enum LibraryStatus {
  /// Todavía no se ha comprobado el permiso.
  unknown,

  /// Hay permiso: las canciones pueden mostrarse.
  ready,

  /// El usuario debe conceder el permiso de audio.
  needsPermission,

  /// Permiso denegado definitivamente o error inesperado al leer.
  error,
}

/// ¿La ruta [path] está dentro de una carpeta de WhatsApp?
///
/// WhatsApp guarda los audios que recibe en carpetas como
/// `…/WhatsApp/Media/WhatsApp Audio/`, `…/Android/media/com.whatsapp/…` o
/// `…/com.whatsapp.w4b/…` (WhatsApp Business). Se revisa segmento por
/// segmento en minúsculas para cubrir todas las variantes (también
/// «WhatsApp Business») sin importar mayúsculas ni el idioma de la carpeta.
bool isWhatsAppPath(String path) {
  final normalized = path.replaceAll('\\', '/').toLowerCase();
  if (normalized.isEmpty) return false;
  return normalized.split('/').any((segment) => segment.contains('whatsapp'));
}

/// Estado completo de la biblioteca, en un solo objeto inmutable.
class LibraryState {
  const LibraryState({
    this.status = LibraryStatus.unknown,
    this.songs = const [],
    this.scanning = false,
  });

  final LibraryStatus status;

  /// Canciones visibles, la más reciente primero.
  final List<Song> songs;

  /// `true` mientras se consulta MediaStore.
  final bool scanning;
}

/// Lee la biblioteca desde MediaStore y la guarda en caché.
///
/// La UI nunca llama a MediaStore: solo usa [libraryProvider] y los métodos
/// del controlador de abajo.
class LibraryService {
  LibraryService(this._store, {OnAudioQuery? query})
      : _query = query ?? OnAudioQuery();

  final LocalStore _store;
  final OnAudioQuery _query;

  Future<bool> hasPermission() async {
    // Android 13+ → READ_MEDIA_AUDIO. Android 12 y anteriores → almacenamiento.
    if (await Permission.audio.isGranted) return true;
    return Permission.storage.isGranted;
  }

  /// Pide el permiso de audio y, si se concede, el de notificaciones (opcional:
  /// sin él solo se pierden los controles en la notificación).
  Future<bool> requestPermission() async {
    final audio = await Permission.audio.request();
    final granted = audio.isGranted || await Permission.storage.request().isGranted;
    if (granted) await Permission.notification.request();
    return granted;
  }

  /// Consulta MediaStore. Android mantiene ese índice al día, así que no hace
  /// falta recorrer archivos. Descarta filas sin URI o sin duración.
  Future<List<Song>> scan() async {
    final rows = await _query.querySongs(
      sortType: SongSortType.DATE_ADDED,
      orderType: OrderType.DESC_OR_GREATER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );
    final songs = rows
        .where((row) => (row.uri ?? row.data).isNotEmpty)
        .where((row) => (row.duration ?? 0) > 0)
        // Los audios dentro de carpetas de WhatsApp (notas de voz, audios
        // reenviados…) no son música: se ignoran siempre.
        .where((row) => !isWhatsAppPath(row.data))
        .map(_toSong)
        .toList(growable: false);
    await _store.writeCachedSongs(songs);
    return songs;
  }

  Song _toSong(SongModel row) => Song(
        id: row.id,
        title: _clean(row.title, 'Sin título'),
        artist: _clean(row.artist, 'Desconocido'),
        album: _clean(row.album, 'Desconocido'),
        uri: row.uri ?? row.data,
        durationMs: row.duration ?? 0,
        track: row.track ?? 0,
        dateAdded: row.dateAdded ?? 0,
      );

  String _clean(String? value, String fallback) =>
      (value ?? '').trim().isEmpty ? fallback : value!.trim();
}

/// Mantiene el estado de la biblioteca y decide cuándo escanear.
class LibraryController extends Notifier<LibraryState> {
  bool _started = false;
  bool _scanning = false;

  /// Todas las canciones escaneadas, antes de aplicar la duración mínima.
  List<Song> _all = const [];

  @override
  LibraryState build() {
    // Si el usuario cambia la duración mínima, la lista se refresca sola.
    ref.listen(settingsProvider, (previous, next) {
      if (previous?.minimumMs != next.minimumMs) applySettings();
    });
    return const LibraryState();
  }

  LibraryService get _service => ref.read(libraryServiceProvider);
  LocalStore get _store => ref.read(localStoreProvider);

  /// Se llama una vez al abrir la app: pinta la caché al instante, comprueba
  /// el permiso y escanea en segundo plano si ya está concedido.
  Future<void> load() async {
    if (_started) return;
    _started = true;

    _all = _store.readCachedSongs();
    final granted = await _service.hasPermission();
    if (_all.isNotEmpty && granted) state = _state(scanning: true);

    if (!granted) {
      state = _state(status: LibraryStatus.needsPermission);
      return;
    }
    await rescan();
  }

  /// Pide el permiso de audio. Si el usuario ya lo había bloqueado, Android no
  /// muestra el diálogo: hay que concederlo desde los ajustes del sistema.
  Future<void> requestPermission() async {
    final granted = await _service.requestPermission();
    // Si se deniega (o queda bloqueado para siempre) se vuelve a mostrar la
    // tarjeta de permiso, con el botón para abrir los ajustes de Android.
    state = _state(
      status: granted ? LibraryStatus.ready : LibraryStatus.needsPermission,
    );
    if (granted) await rescan();
  }

  Future<void> rescan() async {
    if (_scanning) return;
    _scanning = true;
    state = _state(scanning: true);
    try {
      _all = await _service.scan();
      state = _state(status: LibraryStatus.ready);
    } catch (_) {
      state = _state(status: LibraryStatus.error);
    } finally {
      _scanning = false;
    }
  }

  /// Vuelve a calcular la lista visible con el ajuste actual.
  void applySettings() => state = _state();

  /// Construye el estado aplicando el filtro de duración mínima.
  ///
  /// Se unen las canciones escaneadas con las que descargó la app (ver
  /// «Descubrir»): esos archivos viven en una carpeta propia y MediaStore no
  /// siempre los indexa, pero deben aparecer y reproducirse igual.
  LibraryState _state({LibraryStatus? status, bool scanning = false}) {
    final minimum = ref.read(settingsProvider).minimumMs;
    // Sin permiso (o antes de escanear) no se mezclan descargas: la UI de
    // permiso/error es la que manda y `songs` debe quedar vacío.
    final current = status ?? state.status;
    final all = current == LibraryStatus.ready ? _withDownloads(_all) : _all;
    // Segunda barrera: aunque el caché sea de una versión anterior, nada que
    // esté dentro de una carpeta de WhatsApp se muestra ni se reproduce.
    final visible =
        all.where((s) => !isWhatsAppPath(s.uri)).toList(growable: false);
    return LibraryState(
      status: current,
      scanning: scanning,
      songs: minimum == 0
          ? visible
          : visible.where((s) => s.durationMs >= minimum).toList(growable: false),
    );
  }

  /// Añade las descargas al final, sin duplicar lo que ya indexó MediaStore.
  List<Song> _withDownloads(List<Song> scanned) {
    final downloaded = _store.readDownloadedSongs();
    if (downloaded.isEmpty) return scanned;

    String key(Song song) =>
        '${song.title.toLowerCase().trim()}|${song.artist.toLowerCase().trim()}';
    final seen = scanned.map(key).toSet();
    final extra = downloaded.where((song) => seen.add(key(song))).toList(growable: false);
    return extra.isEmpty ? scanned : [...scanned, ...extra];
  }

  /// Vuelve a pintar la biblioteca con las descargas más recientes.
  ///
  /// Tras descargar, la app aún puede estar en `needsPermission` (no hay
  /// biblioteca escaneada); ahí no se fuerza el estado `ready`: la canción
  /// aparecerá en cuanto el usuario conceda el permiso y se escanee.
  void refreshDownloads() {
    if (state.status != LibraryStatus.ready) return;
    state = _state();
  }
}

final libraryServiceProvider = Provider<LibraryService>(
  (ref) => LibraryService(ref.read(localStoreProvider)),
);

final libraryProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);
