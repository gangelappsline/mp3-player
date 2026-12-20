import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:audixa_player/features/player/player_provider.dart';
import 'package:audixa_player/services/settings.dart';

import 'queue_test.dart' show FakeAudioHandler;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('Settings (configuración de reproducción)', () {
    test('valores por defecto cuando no hay nada guardado', () async {
      final settings = await Settings.load();

      expect(settings.shuffle, isFalse);
      expect(settings.repeat, AudioServiceRepeatMode.none);
      expect(settings.speed, 1.0);
    });

    test('lee aleatorio, repetición y velocidad guardados', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'playback_shuffle': true,
        'playback_repeat': 'one',
        'playback_speed': 1.5,
      });

      final settings = await Settings.load();

      expect(settings.shuffle, isTrue);
      expect(settings.repeat, AudioServiceRepeatMode.one);
      expect(settings.speed, 1.5);
    });

    test('la velocidad se limita al rango del selector (0.5–2.0)', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{'playback_speed': 99});

      expect((await Settings.load()).speed, 2.0);
    });

    test('una repetición desconocida cae en "none"', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{'playback_repeat': '???'});

      expect((await Settings.load()).repeat, AudioServiceRepeatMode.none);
    });
  });

  group('PlayerController guarda lo que el usuario cambia', () {
    test('aleatorio, repetición y velocidad quedan en disco para la próxima sesión', () async {
      final container = ProviderContainer(overrides: [
        audioHandlerProvider.overrideWithValue(FakeAudioHandler()),
      ]);
      addTearDown(container.dispose);
      final player = container.read(playerProvider.notifier);

      await player.toggleShuffle();
      await player.cycleRepeat();
      await player.setSpeed(1.5);

      final state = container.read(playerProvider);
      expect(state.shuffle, isTrue);
      expect(state.repeat, AudioServiceRepeatMode.all);
      expect(state.speed, 1.5);

      // Lo que quedó en disco es lo que main() va a restaurar al abrir la app.
      final reloaded = await Settings.load();
      expect(reloaded.shuffle, isTrue);
      expect(reloaded.repeat, AudioServiceRepeatMode.all);
      expect(reloaded.speed, 1.5);
    });

    test('activar y desactivar el aleatorio guarda el estado final', () async {
      final container = ProviderContainer(overrides: [
        audioHandlerProvider.overrideWithValue(FakeAudioHandler()),
      ]);
      addTearDown(container.dispose);
      final player = container.read(playerProvider.notifier);

      await player.toggleShuffle();
      await player.toggleShuffle();

      expect(container.read(playerProvider).shuffle, isFalse);
      expect((await Settings.load()).shuffle, isFalse);
    });

    test('la velocidad se guarda limitada al rango válido', () async {
      final container = ProviderContainer(overrides: [
        audioHandlerProvider.overrideWithValue(FakeAudioHandler()),
      ]);
      addTearDown(container.dispose);
      final player = container.read(playerProvider.notifier);

      await player.setSpeed(10);

      expect(container.read(playerProvider).speed, 2.0);
      expect((await Settings.load()).speed, 2.0);
    });
  });
}
