import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/theme_controller.dart';
import '../../library/presentation/library_provider.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}
class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _crossfade = false;
  bool _gapless = true;
  double _minimumSeconds = 0;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() { _crossfade = prefs.getBool('crossfade') ?? false; _gapless = prefs.getBool('gapless') ?? true; _minimumSeconds = prefs.getDouble('minimum_seconds') ?? 0; });
  }
  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final mode = ref.watch(themeModeProvider);
    final library = ref.watch(libraryProvider);
    return ListView(padding: const EdgeInsets.all(16), children: [
      _Section(title: t.appearance, children: [
        ListTile(leading: const Icon(Icons.palette_outlined), title: Text(t.appearance), subtitle: Text(switch (mode) { ThemeMode.light => 'Claro', ThemeMode.dark => 'Oscuro', _ => t.followSystem }), trailing: const Icon(Icons.chevron_right), onTap: () => showModalBottomSheet<void>(context: context, builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [for (final option in [(ThemeMode.system, t.followSystem), (ThemeMode.light, 'Claro'), (ThemeMode.dark, 'Oscuro')]) RadioListTile<ThemeMode>(title: Text(option.$2), value: option.$1, groupValue: mode, onChanged: (value) { if (value != null) ref.read(themeModeProvider.notifier).setMode(value); Navigator.pop(context); })])))),
      ]),
      _Section(title: 'Reproducción', children: [
        SwitchListTile(title: const Text('Reproducción gapless'), subtitle: const Text('Transiciones sin silencio cuando el formato lo permite'), value: _gapless, onChanged: (v) async { setState(() => _gapless = v); final prefs = await SharedPreferences.getInstance(); await prefs.setBool('gapless', v); }),
        SwitchListTile(title: const Text('Crossfade'), subtitle: const Text('Fundido entre pistas (próximamente)'), value: _crossfade, onChanged: (v) async { setState(() => _crossfade = v); final prefs = await SharedPreferences.getInstance(); await prefs.setBool('crossfade', v); }),
        ListTile(title: const Text('Duración mínima de pista'), subtitle: Text('${_minimumSeconds.toStringAsFixed(0)} s'), trailing: SizedBox(width: 170, child: Slider(min: 0, max: 120, divisions: 12, value: _minimumSeconds, onChanged: (v) => setState(() => _minimumSeconds = v), onChangeEnd: (v) async { final prefs = await SharedPreferences.getInstance(); await prefs.setDouble('minimum_seconds', v); }))),
      ]),
      _Section(title: 'Biblioteca', children: [ListTile(leading: const Icon(Icons.library_music_outlined), title: Text('${library.songs.length} canciones indexadas'), subtitle: const Text('Indexación local a través de MediaStore'), trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.read(libraryProvider.notifier).scan()))]),
      _Section(title: 'Privacidad y acerca de', children: const [ListTile(leading: Icon(Icons.lock_outline), title: Text('Los archivos de audio permanecen en tu dispositivo')), ListTile(leading: Icon(Icons.info_outline), title: Text('Sonata · versión 1.0.0'))]),
    ]);
  }
}
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children}); final String title; final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))), ...children])));
}
