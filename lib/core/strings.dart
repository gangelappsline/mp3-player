import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Todos los textos visibles de la app, en español e inglés.
///
/// Para añadir un idioma: agrega el código en [supportedLocales] y una rama en
/// cada getter. Para añadir un texto: crea un getter aquí y úsalo con
/// `AppStrings.of(context).miTexto`.
class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = [Locale('es'), Locale('en')];

  /// `flutter_localizations` (Material, Cupertino, widgets) más [AppStrings].
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    _StringsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings)!;

  bool get _en => locale.languageCode == 'en';

  String _t(String es, String en) => _en ? en : es;

  /// Lista localizada: `_l([[es...], [en...]])`.
  List<String> _l(List<List<String>> pair) => _en ? pair[1] : pair[0];

  // General
  String get appName => 'Audixa';
  String get home => _t('Inicio', 'Home');
  String get library => _t('Biblioteca', 'Library');
  String get playlists => _t('Listas', 'Playlists');
  String get equalizer => _t('Ecualizador', 'Equalizer');
  String get settings => _t('Ajustes', 'Settings');
  String get songs => _t('canciones', 'songs');
  String get albums => _t('Álbumes', 'Albums');
  String get artists => _t('Artistas', 'Artists');
  String get cancel => _t('Cancelar', 'Cancel');
  String get save => _t('Guardar', 'Save');
  String get delete => _t('Eliminar', 'Delete');
  String get rename => _t('Renombrar', 'Rename');
  String get retry => _t('Reintentar', 'Retry');

  // Permiso y estados vacíos
  String get permissionTitle => _t(
        'Tu música, en tu dispositivo',
        'Your music, on your device',
      );
  String get permissionBody => _t(
        'Permite el acceso al audio para indexar y reproducir música local. '
            'Audixa no sube tus archivos.',
        'Allow audio access to index and play local music. '
            'Audixa never uploads your files.',
      );
  String get grantPermission => _t('Permitir acceso', 'Allow access');
  String get openSettings => _t(
        'Abrir ajustes de Android',
        'Open Android settings',
      );
  String get scanError => _t(
        'No se pudo leer la biblioteca. Inténtalo de nuevo.',
        'Could not read the library. Try again.',
      );
  String get noSongs => _t('No se encontró música', 'No music found');
  String get noSongsBody => _t(
        'Añade audio al dispositivo y vuelve a escanear.',
        'Add audio to this device and scan again.',
      );
  String get noMatches => _t('Sin coincidencias', 'No matches');
  String get scan => _t('Escanear biblioteca', 'Scan library');

  // Inicio
  String get recentlyAdded => _t('Añadido recientemente', 'Recently added');
  String trackCount(int count) => _t('$count pistas', '$count tracks');
  String get libraryIntro => _t('Tu colección, a tu ritmo', 'Your music, your pace');

  // Biblioteca
  String get searchHint => _t(
        'Buscar canciones, artistas, álbumes',
        'Search tracks, artists, albums',
      );
  String get allSongs => _t('Canciones', 'Songs');

  // Reproducción
  String get nowPlaying => _t('Reproduciendo', 'Now playing');
  String get queue => _t('Cola', 'Queue');
  String get queueEmpty => _t('La cola está vacía', 'The queue is empty');
  String get speed => _t('Velocidad', 'Speed');
  String get shuffle => _t('Aleatorio', 'Shuffle');
  String get repeat => _t('Repetir', 'Repeat');
  String get favoriteAdd => _t('Añadir a favoritos', 'Add to favorites');
  String get favoriteRemove => _t('Quitar de favoritos', 'Remove from favorites');
  String get playbackError => _t(
        'No se pudo reproducir esta pista.',
        'This track could not be played.',
      );

  // Listas
  String get favorites => _t('Favoritos', 'Favorites');
  String get noFavorites => _t(
        'Marca canciones con el corazón para verlas aquí.',
        'Tap the heart on a track to see it here.',
      );
  String get newPlaylist => _t('Nueva lista', 'New playlist');
  String get playlistName => _t('Nombre', 'Name');
  String get playlistEmpty => _t(
        'La lista aún está vacía',
        'This playlist is still empty',
      );
  String get playlistsEmpty => _t(
        'Crea una lista para organizar tu música.',
        'Create a playlist to organize your music.',
      );
  String get addSongs => _t('Añadir canciones', 'Add songs');
  String get songActions => _t('Opciones de la canción', 'Song options');
  String get addToQueue => _t(
        'Agregar a la cola de reproducción',
        'Add to playback queue',
      );
  String get addedToQueue =>
      _t('Agregada a la cola de reproducción', 'Added to the playback queue');
  String get addToPlaylist => _t('Agregar a lista', 'Add to playlist');
  String addedToPlaylist(String name) =>
      _t('Agregada a «$name»', 'Added to “$name”');
  String get queueNext => _t('Reproducir siguiente', 'Play next');
  String get clearQueue => _t('Vaciar la cola', 'Clear queue');
  String get deletePlaylistTitle => _t('¿Eliminar la lista?', 'Delete playlist?');
  String get deletePlaylistBody => _t(
        'Solo se elimina la lista; tus archivos de audio no se tocan.',
        'Only the playlist is removed; your audio files stay untouched.',
      );

  // Ajustes
  String get appearance => _t('Apariencia', 'Appearance');
  String get themeSystem => _t('Seguir sistema', 'Follow system');
  String get themeLight => _t('Claro', 'Light');
  String get themeDark => _t('Oscuro', 'Dark');
  String get playback => _t('Reproducción', 'Playback');
  String get minimumDuration => _t('Duración mínima', 'Minimum duration');
  String get minimumDurationBody => _t(
        'Oculta pistas más cortas (por ejemplo, avisos de voz).',
        'Hide tracks shorter than this (voice notes, etc.).',
      );
  String seconds(int value) => _t('$value s', '$value s');
  String get privacy => _t('Privacidad', 'Privacy');
  String get privacyBody => _t(
        'Los archivos de audio permanecen en tu dispositivo.',
        'Audio files never leave your device.',
      );
  String version(String value) => 'Audixa $value';

  // Descubrir (catálogo con licencia libre)
  String get discover => _t('Descubrir', 'Discover');
  String get discoverTitle => _t('Descubrir música', 'Discover music');
  String get discoverSearchHint => _t(
        'Busca artistas, álbumes o estilos',
        'Search artists, albums or genres',
      );
  String get discoverIntroTitle =>
      _t('Música libre, en tu teléfono', 'Free music, on your phone');
  String get discoverIntroBody => _t(
        'Busca en Internet Archive y descarga audios con licencia Creative '
            'Commons o de dominio público. Quedan en tu carpeta de música y se '
            'reproducen como cualquier otra pista.',
        'Search Internet Archive and download Creative Commons or public '
            'domain audio. It lands in your music folder and plays like any '
            'other track.',
      );
  String get discoverLegalTitle =>
      _t('Contenido con licencia', 'Licensed content');
  String get discoverLegalBody => _t(
        'Solo se ofrece música con licencia abierta. Descargar audio de '
            'YouTube o Spotify no está permitido por sus términos de servicio '
            'ni por la ley de derechos de autor.',
        'Only openly licensed music is offered. Downloading audio from YouTube '
            'or Spotify is not allowed by their terms of service or copyright '
            'law.',
      );
  String get tryThese => _t('Prueba con', 'Try');
  List<String> get discoverSuggestions => _l([
        ['Jazz', 'Piano', 'Lo-fi'],
        ['Chiptune', 'Clásica', 'Ambient'],
      ]);
  String get discoverEmpty => _t(
        'Sin resultados. Prueba con un artista, un género o una palabra en inglés.',
        'No results. Try an artist, a genre, or a different word.',
      );
  String get discoverDownload => _t('Descargar', 'Download');
  String get discoverDownloading => _t('Descargando', 'Downloading');
  String get discoverSaving => _t('Guardando en el dispositivo', 'Saving to device');
  String get discoverDownloaded =>
      _t('Descargada. Ya está en tu biblioteca.', 'Downloaded. It is in your library now.');
  String get playNow => _t('Reproducir', 'Play');

  // Efectos de la carátula (Now Playing)
  String get effectsTitle => _t('Efectos visuales', 'Visual effects');
  String get effectsHint =>
      _t('Desliza la carátula', 'Swipe the artwork');
  String get effectVinyl => _t('Vinilo', 'Vinyl');
  String get effectRipple => _t('Ondas', 'Ripples');
  String get effectOrbit => _t('Órbitas', 'Orbits');
  String get effectBars => _t('Ecualizador', 'Equalizer');
  String get effectCover => _t('Portada', 'Cover');

  // Ecualizador
  String get equalizerEnabled => _t('Activar ecualizador', 'Enable equalizer');
  String get preset => _t('Preset', 'Preset');
  String get custom => _t('Personalizado', 'Custom');
  String get equalizerNote => _t(
        'Los ajustes se guardan en el dispositivo. El procesamiento de audio '
            'nativo todavía no está conectado (ver README).',
        'Settings are saved on this device. Native audio processing is not '
            'connected yet (see README).',
      );
}

class _StringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _StringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppStrings.supportedLocales.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) => SynchronousFuture(AppStrings(locale));

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => false;
}
