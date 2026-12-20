import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias simples de la app (tema, duración mínima y reproducción).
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
    this.shuffle = false,
    this.repeat = AudioServiceRepeatMode.none,
    this.speed = 1.0,
  });

  final ThemeMode theme;

  /// Pistas más cortas que esto no aparecen en la biblioteca.
  final int minimumMs;

  /// Modo aleatorio guardado: al volver a abrir la app se restaura.
  final bool shuffle;

  /// Modo de repetición guardado (none / all / one).
  final AudioServiceRepeatMode repeat;

  /// Velocidad de reproducción guardada.
  final double speed;

  static const defaults = Settings();

  Settings copyWith({
    ThemeMode? theme,
    int? minimumMs,
    bool? shuffle,
    AudioServiceRepeatMode? repeat,
    double? speed,
  }) => Settings(
        theme: theme ?? this.theme,
        minimumMs: minimumMs ?? this.minimumMs,
        shuffle: shuffle ?? this.shuffle,
        repeat: repeat ?? this.repeat,
        speed: speed ?? this.speed,
      );

  static const themeKey = 'theme_mode';
  static const minimumKey = 'minimum_seconds';
  static const shuffleKey = 'playback_shuffle';
  static const repeatKey = 'playback_repeat';
  static const speedKey = 'playback_speed';

  /// Rango válido de velocidad (el mismo que el selector de "Reproduciendo").
  static const minSpeed = 0.5;
  static const maxSpeed = 2.0;

  static Future<Settings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return Settings(
      theme: switch (prefs.getString(themeKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      minimumMs: ((prefs.getDouble(minimumKey) ?? 0) * 1000).round(),
      shuffle: prefs.getBool(shuffleKey) ?? false,
      repeat: switch (prefs.getString(repeatKey)) {
        'all' => AudioServiceRepeatMode.all,
        'one' => AudioServiceRepeatMode.one,
        _ => AudioServiceRepeatMode.none,
      },
      speed: (prefs.getDouble(speedKey) ?? 1.0).clamp(minSpeed, maxSpeed).toDouble(),
    );
  }

  static Future<void> _writeString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  static Future<void> _writeBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  static Future<void> _writeSeconds(String key, int milliseconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(key, milliseconds / 1000);
  }

  static Future<void> _writeDouble(String key, double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(key, value);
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

  /// Guarda el modo aleatorio para que la próxima sesión siga en aleatorio.
  Future<void> setShuffle(bool value) async {
    state = state.copyWith(shuffle: value);
    await Settings._writeBool(Settings.shuffleKey, value);
  }

  /// Guarda el modo de repetición para la próxima sesión.
  Future<void> setRepeat(AudioServiceRepeatMode mode) async {
    state = state.copyWith(repeat: mode);
    await Settings._writeString(
      Settings.repeatKey,
      switch (mode) {
        AudioServiceRepeatMode.all => 'all',
        AudioServiceRepeatMode.one => 'one',
        _ => 'none',
      },
    );
  }

  /// Guarda la velocidad de reproducción para la próxima sesión.
  Future<void> setSpeed(double value) async {
    final speed = value.clamp(Settings.minSpeed, Settings.maxSpeed).toDouble();
    state = state.copyWith(speed: speed);
    await Settings._writeDouble(Settings.speedKey, speed);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, Settings>(SettingsController.new);

/// Atajo para el tema actual: `ref.watch(themeModeProvider)`.
final themeModeProvider = Provider<ThemeMode>(
  (ref) => ref.watch(settingsProvider.select((s) => s.theme)),
);
