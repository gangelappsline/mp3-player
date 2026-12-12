import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../services/equalizer.dart';
import '../../services/local_store.dart';

/// Ecualizador visual de 10 bandas.
///
/// Guarda el estado en el dispositivo, pero **todavía no procesa el audio**:
/// para eso hay que conectar las bandas al `AudioSessionId` del reproductor
/// (ver README, sección “Pendientes”).
class EqualizerPage extends ConsumerWidget {
  const EqualizerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final settings = ref.watch(equalizerProvider);
    final controller = ref.read(equalizerProvider.notifier);
    final presets = EqualizerSettings.presets.keys.toList();

    // El preset activo, o null si el usuario movió una banda a mano.
    final selected = presets.contains(settings.preset) ? settings.preset : null;

    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: SwitchListTile(
          title: Text(t.equalizerEnabled),
          value: settings.enabled,
          onChanged: controller.setEnabled,
        ),
      ),
      const SizedBox(height: 12),
      InputDecorator(
        decoration: InputDecoration(
          labelText: t.preset,
          border: const OutlineInputBorder(),
        ),
        child: DropdownButtonHideUnderline(
          // key: al mover una banda el preset pasa a "custom" y hay que
          // reconstruir el desplegable con el valor nuevo.
          child: DropdownButton<String>(
            key: ValueKey(selected),
            isExpanded: true,
            value: selected,
            hint: Text(t.custom),
            items: [
              for (final preset in presets)
                DropdownMenuItem(value: preset, child: Text(preset)),
            ],
            onChanged: (value) {
              if (value != null) controller.setPreset(value);
            },
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: 260,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var band = 0; band < EqualizerSettings.bandLabels.length; band++)
                  Expanded(
                    child: Column(children: [
                      Text(settings.gains[band].toStringAsFixed(0),
                          style: Theme.of(context).textTheme.labelSmall),
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Slider(
                            min: -12,
                            max: 12,
                            value: settings.gains[band].clamp(-12, 12),
                            onChanged: settings.enabled
                                ? (value) => controller.setGain(band, value)
                                : null,
                          ),
                        ),
                      ),
                      RotatedBox(
                        quarterTurns: 3,
                        child: Text(EqualizerSettings.bandLabels[band],
                            style: Theme.of(context).textTheme.labelSmall),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(t.equalizerNote, style: Theme.of(context).textTheme.bodySmall),
      ),
    ]);
  }
}
