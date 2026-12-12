import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Catálogo pequeño en español/inglés; mantener aquí los textos visibles.
class AppStrings {
  const AppStrings(this.locale);
  final Locale locale;
  static const supportedLocales = [Locale('es'), Locale('en')];
  static const localizationsDelegates = [
    _StringsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ];
  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings)!;

  bool get isEnglish => locale.languageCode == 'en';
  String get appName => 'Sonata';
  String get home => isEnglish ? 'Home' : 'Inicio';
  String get library => isEnglish ? 'Library' : 'Biblioteca';
  String get playlists => isEnglish ? 'Playlists' : 'Listas';
  String get equalizer => isEnglish ? 'Equalizer' : 'Ecualizador';
  String get settings => isEnglish ? 'Settings' : 'Ajustes';
  String get songs => isEnglish ? 'Songs' : 'Canciones';
  String get albums => isEnglish ? 'Albums' : 'Álbumes';
  String get artists => isEnglish ? 'Artists' : 'Artistas';
  String get folders => isEnglish ? 'Folders' : 'Carpetas';
  String get recentlyAdded => isEnglish ? 'Recently added' : 'Añadido recientemente';
  String get permissionTitle => isEnglish ? 'Your music, on your device' : 'Tu música, en tu dispositivo';
  String get permissionBody => isEnglish
      ? 'Allow audio access to index and play local music. Sonata does not upload your files.'
      : 'Permite el acceso al audio para indexar y reproducir música local. Sonata no sube tus archivos.';
  String get grantPermission => isEnglish ? 'Allow access' : 'Permitir acceso';
  String get scanAgain => isEnglish ? 'Scan library' : 'Escanear biblioteca';
  String get search => isEnglish ? 'Search tracks, artists, albums' : 'Buscar canciones, artistas, álbumes';
  String get noSongs => isEnglish ? 'No music found' : 'No se encontró música';
  String get noSongsBody => isEnglish ? 'Add audio to your device and scan again.' : 'Añade audio al dispositivo y vuelve a escanear.';
  String get nowPlaying => isEnglish ? 'Now playing' : 'Reproduciendo';
  String get queue => isEnglish ? 'Queue' : 'Cola';
  String get favorites => isEnglish ? 'Favorites' : 'Favoritos';
  String get appearance => isEnglish ? 'Appearance' : 'Apariencia';
  String get followSystem => isEnglish ? 'Follow system' : 'Seguir sistema';
}

class _StringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _StringsDelegate();
  @override
  bool isSupported(Locale locale) => ['es', 'en'].contains(locale.languageCode);
  @override
  Future<AppStrings> load(Locale locale) => SynchronousFuture(AppStrings(locale));
  @override
  bool shouldReload(_StringsDelegate old) => false;
}
