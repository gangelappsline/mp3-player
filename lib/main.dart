import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'app_shell.dart';
import 'core/audio_handler.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'features/player/player_provider.dart';
import 'services/local_store.dart';
import 'services/settings.dart';

/// Arranque de la app. El orden importa:
///
/// 1. Abrir las cajas de Hive (datos locales).
/// 2. Leer los ajustes guardados.
/// 3. Iniciar el motor de audio en segundo plano (audio_service).
/// 4. Lanzar la UI pasando esas instancias a Riverpod como overrides.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  await Hive.openBox<dynamic>(LocalStore.libraryBox);
  await Hive.openBox<dynamic>(LocalStore.equalizerBox);

  final settings = await Settings.load();
  final handler = await AudioService.init(
    builder: AudixaAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.audixa.audio',
      androidNotificationChannelName: 'Audixa · reproducción',
      androidNotificationChannelDescription: 'Controles de reproducción de Audixa',
      androidStopForegroundOnPause: false,
      // Icono vectorial (silueta blanca): el sistema lo pinta a 24dp.
      androidNotificationIcon: 'drawable/ic_audixa_notification',
    ),
  );

  // La configuración de reproducción (aleatorio, repetición y velocidad) se
  // guarda al cambiarla: aquí se restaura tal cual quedó la última sesión, así
  // si el usuario escuchaba en aleatorio a 1.5x, seguirá igual. `playbackState`
  // es un BehaviorSubject, así que la UI recibe estos valores al suscribirse.
  try {
    if (settings.shuffle) await handler.setShuffleMode(AudioServiceShuffleMode.all);
    if (settings.repeat != AudioServiceRepeatMode.none) {
      await handler.setRepeatMode(settings.repeat);
    }
    if (settings.speed != 1.0) await handler.setSpeed(settings.speed);
  } catch (error) {
    // Si el motor aún no acepta la configuración, la app arranca igualmente
    // con los valores por defecto.
    debugPrint('No se pudo restaurar la reproducción guardada: $error');
  }

  runApp(ProviderScope(
    overrides: [
      audioHandlerProvider.overrideWithValue(handler),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: const AudixaApp(),
  ));
}

class AudixaApp extends ConsumerWidget {
  const AudixaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Audixa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const AppShell(),
    );
  }
}
