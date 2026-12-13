import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/strings.dart';
import 'features/discover/discover_page.dart';
import 'features/home/home_page.dart';
import 'features/library/library_page.dart';
import 'features/player/mini_player.dart';
import 'features/player/now_playing_page.dart';
import 'features/playlists/playlists_page.dart';
import 'features/settings/settings_page.dart';
import 'services/library.dart';

/// Esqueleto de la app: barra superior, 5 pestañas, mini reproductor y
/// navegación inferior.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Carga la biblioteca la primera vez que se pinta la UI.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(libraryProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final library = ref.watch(libraryProvider);

    final tabs = <_Tab>[
      _Tab(t.home, Icons.home_outlined, Icons.home_rounded,
          HomePage(onNavigate: (index) => setState(() => _tab = index))),
      _Tab(t.library, Icons.library_music_outlined, Icons.library_music_rounded,
          const LibraryPage()),
      _Tab(t.discover, Icons.travel_explore_outlined, Icons.travel_explore_rounded,
          const DiscoverPage()),
      _Tab(t.playlists, Icons.queue_music_outlined, Icons.queue_music_rounded,
          const PlaylistsPage()),
      _Tab(t.settings, Icons.settings_outlined, Icons.settings_rounded,
          const SettingsPage()),
    ];
    // El botón de escanear solo tiene sentido con permiso ya concedido.
    final canScan =
        (_tab == 0 || _tab == 1) && library.status == LibraryStatus.ready;

    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[_tab].label),
        actions: [
          if (canScan)
            IconButton(
              tooltip: t.scan,
              onPressed: library.scanning
                  ? null
                  : () => ref.read(libraryProvider.notifier).rescan(),
              icon: library.scanning
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [for (final tab in tabs) tab.body],
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        MiniPlayer(onExpand: _openPlayer),
        NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: [
            for (final tab in tabs)
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
          ],
        ),
      ]),
    );
  }

  void _openPlayer() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
      );
}

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, this.body);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget body;
}
