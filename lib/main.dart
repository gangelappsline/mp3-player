import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'core/audio/player_handler.dart';
import 'core/l10n/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/library/presentation/library_provider.dart';
import 'features/player/presentation/providers/player_provider.dart';
import 'features/shell/presentation/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox<dynamic>('library_cache');
  final handler = await AudioService.init(
    builder: () => PlayerHandler(),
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
      playerHandlerProvider.overrideWithValue(handler as PlayerHandler),
      audioRepositoryProvider.overrideWithValue(AudioRepository()),
    ],
    child: const SonataApp(),
  ));
}

class SonataApp extends ConsumerWidget {
  const SonataApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DynamicColorBuilder(
        builder: (lightDynamic, darkDynamic) => MaterialApp(
          title: 'Sonata',
          debugShowCheckedModeBanner: false,
          theme: lightDynamic == null ? AppTheme.light : AppTheme.fromScheme(lightDynamic),
          darkTheme: darkDynamic == null ? AppTheme.dark : AppTheme.fromScheme(darkDynamic),
          themeMode: ref.watch(themeModeProvider),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const AppShell(),
        ),
      );
}
