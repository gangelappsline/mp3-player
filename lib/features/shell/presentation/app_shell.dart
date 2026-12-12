import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../equalizer/presentation/equalizer_page.dart';
import '../../library/domain/song.dart';
import '../../library/presentation/library_provider.dart';
import '../../player/presentation/now_playing_page.dart';
import '../../player/presentation/providers/player_provider.dart';
import '../../playlists/presentation/playlists_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../player/presentation/widgets/mini_player.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(libraryProvider.notifier).initialize());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final state = ref.watch(libraryProvider);
    final titles = [t.home, t.library, t.playlists, t.equalizer, t.settings];
    final pages = [
      _HomePage(onNavigate: (index) => setState(() => _tab = index)),
      const _LibraryPage(),
      const PlaylistsPage(),
      const EqualizerPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_tab]), actions: [
        if (_tab < 2 && state.permissionGranted)
          IconButton(tooltip: t.scanAgain, onPressed: state.loading ? null : () => ref.read(libraryProvider.notifier).scan(), icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        MiniPlayer(onExpand: _openPlayer),
        NavigationBar(selectedIndex: _tab, onDestinationSelected: (index) => setState(() => _tab = index), destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: t.home),
          NavigationDestination(icon: const Icon(Icons.library_music_outlined), selectedIcon: const Icon(Icons.library_music_rounded), label: t.library),
          NavigationDestination(icon: const Icon(Icons.queue_music_outlined), selectedIcon: const Icon(Icons.queue_music_rounded), label: t.playlists),
          NavigationDestination(icon: const Icon(Icons.equalizer_rounded), label: t.equalizer),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings_rounded), label: t.settings),
        ]),
      ]),
    );
  }

  void _openPlayer() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()));
}

class _HomePage extends ConsumerWidget {
  const _HomePage({required this.onNavigate});
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(libraryProvider);
    final t = AppStrings.of(context);
    if (!state.permissionGranted) {
      return Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.headphones_rounded, size: 82, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 20),
        Text(t.permissionTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)), const SizedBox(height: 10),
        Text(t.permissionBody, textAlign: TextAlign.center), const SizedBox(height: 22),
        FilledButton.icon(onPressed: state.loading ? null : () => ref.read(libraryProvider.notifier).requestPermission(), icon: const Icon(Icons.folder_open_rounded), label: Text(t.grantPermission)),
        if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ])));
    }
    final recent = state.songs.take(6).toList();
    return RefreshIndicator(onRefresh: () => ref.read(libraryProvider.notifier).scan(), child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: [
      _WelcomeCard(songCount: state.songs.length, onTap: () => onNavigate(1)),
      const SizedBox(height: 22),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(t.recentlyAdded, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)), TextButton(onPressed: () => onNavigate(1), child: Text(t.library))]),
      if (state.loading && state.songs.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
      if (!state.loading && state.songs.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(t.noSongsBody))),
      ...recent.map((song) => SongTile(song: song, onTap: () => _play(ref, state.songs, song))),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _QuickCard(icon: Icons.album_rounded, title: t.albums, onTap: () => onNavigate(1)),
        _QuickCard(icon: Icons.person_rounded, title: t.artists, onTap: () => onNavigate(1)),
        _QuickCard(icon: Icons.queue_music_rounded, title: t.playlists, onTap: () => onNavigate(2)),
        _QuickCard(icon: Icons.equalizer_rounded, title: t.equalizer, onTap: () => onNavigate(3)),
      ]),
    ]));
  }
}

class _LibraryPage extends ConsumerStatefulWidget {
  const _LibraryPage();
  @override
  ConsumerState<_LibraryPage> createState() => _LibraryPageState();
}
class _LibraryPageState extends ConsumerState<_LibraryPage> {
  final _searchController = TextEditingController();
  String _category = 'songs';
  String _search = '';
  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider);
    final t = AppStrings.of(context);
    final filtered = state.songs.where((s) => '${s.title} ${s.artist} ${s.album}'.toLowerCase().contains(_search.toLowerCase())).toList();
    final categories = [('songs', t.songs), ('albums', t.albums), ('artists', t.artists), ('folders', t.folders)];
    if (!state.permissionGranted) return Center(child: FilledButton(onPressed: () => ref.read(libraryProvider.notifier).requestPermission(), child: Text(t.grantPermission)));
    if (_category == 'albums' || _category == 'artists') {
      final values = filtered.map((s) => _category == 'albums' ? s.album : s.artist).toSet().toList()..sort();
      return Column(children: [_SearchBox(controller: _searchController, hint: t.search, onChanged: (v) => setState(() => _search = v)), _CategoryTabs(items: categories, selected: _category, onSelect: (v) => setState(() => _category = v)), Expanded(child: values.isEmpty ? Center(child: Text(t.noSongs)) : ListView.builder(itemCount: values.length, itemBuilder: (context, i) {
        final value = values[i];
        final count = filtered.where((s) => (_category == 'albums' ? s.album : s.artist) == value).length;
        return ListTile(leading: CircleAvatar(child: Icon(_category == 'albums' ? Icons.album : Icons.person)), title: Text(value), subtitle: Text('$count ${t.songs.toLowerCase()}'), trailing: const Icon(Icons.chevron_right), onTap: () => _showCollection(context, value, filtered.where((s) => (_category == 'albums' ? s.album : s.artist) == value).toList()));
      }))]);
    }
    return Column(children: [
      _SearchBox(controller: _searchController, hint: t.search, onChanged: (v) => setState(() => _search = v)),
      _CategoryTabs(items: categories, selected: _category, onSelect: (v) => setState(() => _category = v)),
      if (_category == 'folders') Padding(padding: const EdgeInsets.all(12), child: Text('Vista de carpetas basada en ubicaciones indexadas por Android MediaStore', style: Theme.of(context).textTheme.bodySmall)),
      Expanded(child: state.loading && state.songs.isEmpty ? const Center(child: CircularProgressIndicator()) : filtered.isEmpty ? Center(child: Text(t.noSongs)) : ListView.builder(itemCount: filtered.length, itemBuilder: (context, index) => SongTile(song: filtered[index], onTap: () => _play(ref, filtered, filtered[index])))),
    ]);
  }
  void _showCollection(BuildContext context, String title, List<Song> songs) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (context) => SafeArea(child: SizedBox(height: MediaQuery.sizeOf(context).height * .7, child: Column(children: [ListTile(title: Text(title, style: Theme.of(context).textTheme.titleLarge)), Expanded(child: ListView.builder(itemCount: songs.length, itemBuilder: (context, i) => SongTile(song: songs[i], onTap: () => _play(ref, songs, songs[i]))))]))));
}

void _play(WidgetRef ref, List<Song> songs, Song selected) {
  final index = songs.indexOf(selected);
  final handler = ref.read(playerHandlerProvider);
  handler.setQueueSongs(songs, startAt: index).then((_) => handler.play());
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller; final String hint; final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: TextField(controller: controller, onChanged: onChanged, decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: hint, filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none), suffixIcon: controller.text.isEmpty ? null : IconButton(onPressed: () { controller.clear(); onChanged(''); }, icon: const Icon(Icons.close)))));
}
class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.items, required this.selected, required this.onSelect});
  final List<(String, String)> items; final String selected; final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: items.map((item) => Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(item.$2), selected: selected == item.$1, onSelected: (_) => onSelect(item.$1))).toList()));
}
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.songCount, required this.onTap}); final int songCount; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(24), child: Ink(padding: const EdgeInsets.all(22), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primaryContainer, Theme.of(context).colorScheme.tertiaryContainer])), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('SONATA', style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 2, fontWeight: FontWeight.bold)), const SizedBox(height: 10), Text('$songCount pistas listas', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), const Text('Tu colección, a tu ritmo') ])), const Icon(Icons.graphic_eq_rounded, size: 48)])));
}
class _QuickCard extends StatelessWidget {
  const _QuickCard({required this.icon, required this.title, required this.onTap}); final IconData icon; final String title; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(width: (MediaQuery.sizeOf(context).width - 46) / 2, child: Card(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [Icon(icon, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 10), Flexible(child: Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)))])))));
}
