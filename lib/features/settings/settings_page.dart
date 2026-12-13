import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../services/library.dart';
import '../../services/settings.dart';
import '../equalizer/equalizer_page.dart';

/// Apariencia, reproducción y datos de la biblioteca.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final library = ref.watch(libraryProvider);

    return ListView(padding: const EdgeInsets.all(16), children: [
      _Section(title: t.appearance, children: [
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: Text(t.appearance),
          subtitle: Text(switch (settings.theme) {
            ThemeMode.light => t.themeLight,
            ThemeMode.dark => t.themeDark,
            ThemeMode.system => t.themeSystem,
          }),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _pickTheme(context, controller, settings.theme, t),
        ),
      ]),
      _Section(title: t.equalizer, children: [
        ListTile(
          leading: const Icon(Icons.equalizer_rounded),
          title: Text(t.equalizer),
          subtitle: Text(t.equalizerNote, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const EqualizerPage()),
          ),
        ),
      ]),
      _Section(title: t.playback, children: [
        ListTile(
          title: Text(t.minimumDuration),
          subtitle: Text(
            '${t.minimumDurationBody}\n${t.seconds(settings.minimumMs ~/ 1000)}',
          ),
          trailing: SizedBox(
            width: 150,
            child: Slider(
              min: 0,
              max: 120,
              divisions: 12,
              value: (settings.minimumMs / 1000).clamp(0, 120),
              label: t.seconds(settings.minimumMs ~/ 1000),
              // La biblioteca escucha este ajuste y se filtra sola.
              onChanged: (value) => controller.setMinimumMs((value * 1000).round()),
            ),
          ),
        ),
      ]),
      _Section(title: t.library, children: [
        ListTile(
          leading: const Icon(Icons.library_music_outlined),
          title: Text(t.trackCount(library.songs.length)),
          subtitle: library.scanning
              ? const LinearProgressIndicator(minHeight: 2)
              : null,
          trailing: IconButton(
            tooltip: t.scan,
            onPressed: library.scanning
                ? null
                : () => ref.read(libraryProvider.notifier).rescan(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
      ]),
      _Section(title: t.privacy, children: [
        ListTile(leading: const Icon(Icons.lock_outline), title: Text(t.privacyBody)),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(t.version('1.0.0')),
        ),
      ]),
    ]);
  }

  Future<void> _pickTheme(
    BuildContext context,
    SettingsController controller,
    ThemeMode current,
    AppStrings t,
  ) {
    final options = {
      ThemeMode.system: t.themeSystem,
      ThemeMode.light: t.themeLight,
      ThemeMode.dark: t.themeDark,
    };
    return showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final entry in options.entries)
            ListTile(
              title: Text(entry.value),
              trailing: entry.key == current ? const Icon(Icons.check_rounded) : null,
              onTap: () async {
                await controller.setTheme(entry.key);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ),
          ...children,
        ]),
      ),
    );
  }
}
