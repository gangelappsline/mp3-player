import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

class EqualizerPage extends StatefulWidget {
  const EqualizerPage({super.key});
  @override
  State<EqualizerPage> createState() => _EqualizerPageState();
}
class _EqualizerPageState extends State<EqualizerPage> {
  static const _labels = ['31 Hz', '62 Hz', '125 Hz', '250 Hz', '500 Hz', '1 kHz', '2 kHz', '4 kHz', '8 kHz', '16 kHz'];
  static const _presets = ['Normal', 'Clásico', 'Dance', 'Flat', 'Folk', 'Heavy Metal', 'Hip-Hop', 'Jazz', 'Pop', 'Rock', 'Personalizado'];
  late List<double> _gains;
  String _preset = 'Normal';
  bool _enabled = false;
  double _preamp = 0;
  @override
  void initState() {
    super.initState();
    final box = Hive.box<dynamic>('library_cache');
    _gains = ((box.get('eq_gains') as List?)?.map((v) => (v as num).toDouble()).toList() ?? List<double>.filled(10, 0));
    _enabled = box.get('eq_enabled') as bool? ?? false;
    _preamp = (box.get('eq_preamp') as num?)?.toDouble() ?? 0;
  }
  Future<void> _persist() async {
    final box = Hive.box<dynamic>('library_cache');
    await box.put('eq_gains', _gains); await box.put('eq_enabled', _enabled); await box.put('eq_preamp', _preamp); await box.put('eq_preset', _preset);
  }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
    Card(child: SwitchListTile(title: const Text('Ecualizador'), subtitle: const Text('Efectos de audio del dispositivo'), value: _enabled, onChanged: (v) { setState(() => _enabled = v); _persist(); })),
    const SizedBox(height: 12),
    DropdownButtonFormField<String>(value: _presets.contains(_preset) ? _preset : 'Normal', decoration: const InputDecoration(labelText: 'Preset', border: OutlineInputBorder()), items: _presets.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(), onChanged: (value) { if (value == null) return; setState(() { _preset = value; _gains = _presetCurve(value); }); _persist(); }),
    const SizedBox(height: 20),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      Row(children: [const Expanded(child: Text('Preamp')), Text('${_preamp.toStringAsFixed(1)} dB')]),
      Slider(min: -12, max: 12, value: _preamp, onChanged: (v) => setState(() => _preamp = v), onChangeEnd: (_) => _persist()),
      const Divider(),
      SizedBox(height: 265, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: List.generate(10, (index) => Expanded(child: Column(children: [Text(_gains[index].toStringAsFixed(0), style: Theme.of(context).textTheme.labelSmall), Expanded(child: RotatedBox(quarterTurns: 3, child: Slider(min: -12, max: 12, value: _gains[index], onChanged: _enabled ? (v) { setState(() { _gains[index] = v; _preset = 'Personalizado'; }); } : null, onChangeEnd: (_) => _persist()))), RotatedBox(quarterTurns: 3, child: Text(_labels[index], style: Theme.of(context).textTheme.labelSmall))])))),
      const SizedBox(height: 12),
      const Text('Nota: la disponibilidad de procesamiento depende de los efectos que exponga el dispositivo Android.'),
    ]))),
    const SizedBox(height: 18),
    const Text('Efectos adicionales', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
    for (final item in ['Bass Boost', 'Virtualizer', 'Loudness Enhancer', 'Reverb']) Card(child: SwitchListTile(title: Text(item), value: false, onChanged: null, secondary: const Icon(Icons.lock_outline_rounded))),
  ]);

  List<double> _presetCurve(String name) {
    const presets = <String, List<double>>{
      'Flat': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      'Normal': [1, 1, 0, 0, 0, 0, 1, 1, 1, 1],
      'Clásico': [3, 2, 1, 0, -1, -1, 0, 1, 2, 3],
      'Dance': [4, 3, 1, 0, 0, -2, -1, 1, 3, 4],
      'Folk': [2, 1, 0, 1, -1, -1, 0, 1, 2, 1],
      'Heavy Metal': [4, 3, 1, 0, -1, 1, 3, 4, 2, 1],
      'Hip-Hop': [4, 3, 0, 2, -1, 1, 0, 1, 3, 3],
      'Jazz': [3, 2, 1, 1, -1, -1, 0, 1, 2, 3],
      'Pop': [-1, 0, 1, 2, 3, 2, 0, -1, -1, 0],
      'Rock': [3, 2, -1, -2, 1, 2, 3, 3, 2, 2],
      'Personalizado': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    };
    return [...(presets[name] ?? presets['Flat']!)];
  }
}
