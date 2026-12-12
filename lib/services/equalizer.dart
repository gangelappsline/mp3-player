import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

/// Estado del ecualizador (solo ajustes visuales por ahora).
///
/// IMPORTANTE: estos valores se guardan, pero todavía **no** se aplican al
/// audio. Para hacerlo hay que construir un `AndroidEqualizer` con el
/// `AudioSessionId` del reproductor. Está documentado en el README.
class EqualizerController extends Notifier<EqualizerSettings> {
  @override
  EqualizerSettings build() => ref.read(localStoreProvider).readEqualizer();

  Future<void> _save(EqualizerSettings value) async {
    state = value;
    await ref.read(localStoreProvider).writeEqualizer(value);
  }

  Future<void> setEnabled(bool enabled) =>
      _save(state.copyWith(enabled: enabled));

  Future<void> setPreset(String preset) => _save(state.copyWith(
        preset: preset,
        gains: EqualizerSettings.presets[preset] ?? EqualizerSettings.flatGains,
      ));

  /// Cambia una banda y marca el preset como personalizado.
  Future<void> setGain(int band, double decibels) {
    final gains = [...state.gains];
    gains[band] = decibels.clamp(-12, 12);
    return _save(state.copyWith(preset: 'custom', gains: gains));
  }
}

final equalizerProvider =
    NotifierProvider<EqualizerController, EqualizerSettings>(EqualizerController.new);
