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
    builder: SonataAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.sonata.audio',
      androidNotificationChannelName: 'Sonata · reproducción',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: false,
      androidNotificationIcon: 'drawable/ic_sonata',
    ),
  );

  runApp(ProviderScope(
    overrides: [
      audioHandlerProvider.overrideWithValue(handler),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: const SonataApp(),
  ));
}

class SonataApp extends ConsumerWidget {
  const SonataApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Sonata',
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
