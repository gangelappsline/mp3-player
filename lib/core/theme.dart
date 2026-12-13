import 'package:flutter/material.dart';

/// Tema Material 3 de la app. Un solo lugar para colores y formas.
///
/// La paleta sale del logo de Audixa (`assets/branding/audixa_logo.png`):
/// un degradado violeta → magenta → cian sobre un azul casi negro.
class AppTheme {
  // Colores del logo.
  static const violet = Color(0xFF7A18F0);
  static const magenta = Color(0xFFF3047B);
  static const cyan = Color(0xFF00E8F0);
  static const midnight = Color(0xFF090718); // fondo exterior del logo
  static const nightSurface = Color(0xFF0E0B22); // fondo del lienzo
  static const nightCard = Color(0xFF171233);

  /// Degradado de marca: izquierda (violeta) → derecha (cian).
  static const brandGradient = LinearGradient(
    colors: [violet, magenta, cyan],
    stops: [0.0, 0.5, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: violet,
      brightness: brightness,
      primary: dark ? const Color(0xFFB98BFF) : violet,
      onPrimary: Colors.white,
      secondary: magenta,
      tertiary: cyan,
      surface: dark ? nightSurface : const Color(0xFFF8F6FF),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: dark ? nightCard : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: .20),
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primary.withValues(alpha: .18),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
        ),
      ),
    );
  }

  /// Texto y iconos que van encima del degradado de marca.
  static const Color onBrand = Colors.white;
}
