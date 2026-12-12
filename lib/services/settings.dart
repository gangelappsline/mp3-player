import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias simples de la app (tema y duración mínima).
///
/// Se leen una vez al arrancar en `main()` y se pasan como override de
/// Riverpod, así ninguna pantalla toca SharedPreferences directamente.
///
/// Para añadir un ajuste: agrega el campo a [Settings] y a [copyWith], su
/// lectura en [load] y una clave `static const` como [themeKey].
class Settings {
  const Settings({
    this.theme = ThemeMode.system,
    this.minimumMs = 0,
  });

  final ThemeMode theme;

  /// Pistas más cortas que esto no aparecen en la biblioteca.
  final int minimumMs;

  static const defaults = Settings();

  Settings copyWith({ThemeMode? theme, int? minimumMs}) => Settings(
        theme: theme ?? this.theme,
        minimumMs: minimumMs ?? this.minimumMs,
      );

  static const themeKey = 'theme_mode';
  static const minimumKey = 'minimum_seconds';

  static Future<Settings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return Settings(
      theme: switch (prefs.getString(themeKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      minimumMs: ((prefs.getDouble(minimumKey) ?? 0) * 1000).round(),
    );
  }

  static Future<void> _writeString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  static Future<void> _writeSeconds(String key, int milliseconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(key, milliseconds / 1000);
  }
}

/// Valores leídos del disco en `main()`. `main()` sobreescribe este provider
/// con `overrideWithValue(await Settings.load())`.
final initialSettingsProvider = Provider<Settings>((ref) => Settings.defaults);

/// Cambiar y leer ajustes: `ref.read(settingsProvider.notifier).setTheme(...)`.
class SettingsController extends Notifier<Settings> {
  @override
  Settings build() => ref.read(initialSettingsProvider);

  Future<void> setTheme(ThemeMode mode) async {
    state = state.copyWith(theme: mode);
    await Settings._writeString(
      Settings.themeKey,
      switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
  }

  Future<void> setMinimumMs(int milliseconds) async {
    state = state.copyWith(minimumMs: milliseconds);
    await Settings._writeSeconds(Settings.minimumKey, milliseconds);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, Settings>(SettingsController.new);

/// Atajo para el tema actual: `ref.watch(themeModeProvider)`.
final themeModeProvider = Provider<ThemeMode>(
  (ref) => ref.watch(settingsProvider.select((s) => s.theme)),
);
