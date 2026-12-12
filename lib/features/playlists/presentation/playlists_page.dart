import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../library/domain/song.dart';
import '../../library/presentation/library_provider.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../player/presentation/providers/player_provider.dart';

class PlaylistsPage extends ConsumerStatefulWidget {
  const PlaylistsPage({super.key});
  @override
  ConsumerState<PlaylistsPage> createState() => _PlaylistsPageState();
}
class _PlaylistsPageState extends ConsumerState<PlaylistsPage> {
  List<Map<String, dynamic>> get _playlists => (Hive.box<dynamic>('library_cache').get('playlists') as List?)
      ?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];

  Future<void> _save(List<Map<String, dynamic>> list) async {
    await Hive.box<dynamic>('library_cache').put('playlists', list);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final playlists = _playlists;
    final favorites = (Hive.box<dynamic>('library_cache').get('favorites') as List?)?.length ?? 0;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.favorite_rounded)), title: Text(t.favorites), subtitle: Text('$favorites ${t.songs.toLowerCase()}'), trailing: const Icon(Icons.chevron_right), onTap: () => _showFavorites(context))),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(t.playlists, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)), IconButton(onPressed: _createPlaylist, icon: const Icon(Icons.add_circle_rounded, size: 30))]),
      if (playlists.isEmpty) Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text('Crea una lista para organizar tu música'))),
      ...playlists.map((playlist) => Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.queue_music_rounded)), title: Text(playlist['name'] as String? ?? 'Lista'), subtitle: Text('${(playlist['ids'] as List?)?.length ?? 0} ${t.songs.toLowerCase()}'), onTap: () => _openPlaylist(playlist), trailing: PopupMenuButton<String>(onSelected: (action) { if (action == 'rename') _rename(playlist); if (action == 'delete') _delete(playlist); }, itemBuilder: (_) => const [PopupMenuItem(value: 'rename', child: Text('Renombrar')), PopupMenuItem(value: 'delete', child: Text('Eliminar'))])))),
    ]);
  }

  Future<void> _createPlaylist() async {
    final name = await _askName('Nueva lista');
    if (name == null || name.trim().isEmpty) return;
    await _save([..._playlists, {'name': name.trim(), 'ids': <int>[] }]);
  }
  Future<void> _rename(Map<String, dynamic> item) async {
    final name = await _askName('Renombrar lista', initial: item['name'] as String? ?? '');
    if (name == null || name.trim().isEmpty) return;
    await _save(_playlists.map((p) => identical(p, item) ? {...p, 'name': name.trim()} : p).toList());
  }
  Future<void> _delete(Map<String, dynamic> item) async => _save(_playlists.where((p) => p['name'] != item['name']).toList());
  Future<String?> _askName(String title, {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(context: context, builder: (context) => AlertDialog(title: Text(title), content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(labelText: 'Nombre')), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Guardar'))]));
  }
  void _openPlaylist(Map<String, dynamic> playlist) {
    final ids = (playlist['ids'] as List?)?.cast<int>() ?? [];
    final all = ref.read(libraryProvider).songs;
    final songs = all.where((s) => ids.contains(s.id)).toList();
    showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (context) => SafeArea(child: SizedBox(height: MediaQuery.sizeOf(context).height * .72, child: Column(children: [ListTile(title: Text(playlist['name'] as String? ?? 'Lista'), trailing: IconButton(onPressed: () => _addSongs(playlist), icon: const Icon(Icons.add))), Expanded(child: songs.isEmpty ? const Center(child: Text('La lista aún está vacía')) : ReorderableListView.builder(itemCount: songs.length, onReorder: (oldIndex, newIndex) async { if (newIndex > oldIndex) newIndex--; final reordered = [...songs]; final moving = reordered.removeAt(oldIndex); reordered.insert(newIndex, moving); await _save(_playlists.map((p) => p['name'] == playlist['name'] ? {...p, 'ids': reordered.map((s) => s.id).toList()} : p).toList()); }, itemBuilder: (context, i) => Dismissible(key: ValueKey(songs[i].id), onDismissed: (_) => _remove(playlist, songs[i]), child: SongTile(song: songs[i], onTap: () { final handler = ref.read(playerHandlerProvider); handler.setQueueSongs(songs, startAt: i).then((_) => handler.play()); }))))]))));
  }
  Future<void> _addSongs(Map<String, dynamic> playlist) async {
    final all = ref.read(libraryProvider).songs;
    final ids = (playlist['ids'] as List?)?.cast<int>() ?? [];
    final selected = <int>{...ids};
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (context) => StatefulBuilder(builder: (context, setModalState) => SafeArea(child: SizedBox(height: MediaQuery.sizeOf(context).height * .75, child: Column(children: [ListTile(title: const Text('Añadir canciones'), trailing: TextButton(onPressed: () async { await _save(_playlists.map((p) => p['name'] == playlist['name'] ? {...p, 'ids': selected.toList()} : p).toList()); if (context.mounted) Navigator.pop(context); }, child: const Text('Guardar'))), Expanded(child: ListView.builder(itemCount: all.length, itemBuilder: (context, index) => CheckboxListTile(value: selected.contains(all[index].id), title: Text(all[index].title), subtitle: Text(all[index].artist), onChanged: (value) => setModalState(() => value == true ? selected.add(all[index].id) : selected.remove(all[index].id)))))]))));
  }
  Future<void> _remove(Map<String, dynamic> playlist, Song song) async => _save(_playlists.map((p) => p['name'] == playlist['name'] ? {...p, 'ids': ((p['ids'] as List?)?.cast<int>() ?? []).where((id) => id != song.id).toList()} : p).toList());
  void _showFavorites(BuildContext context) {
    final ids = (Hive.box<dynamic>('library_cache').get('favorites') as List?)?.cast<int>() ?? [];
    final songs = ref.read(libraryProvider).songs.where((s) => ids.contains(s.id)).toList();
    showModalBottomSheet<void>(context: context, builder: (context) => ListView(children: songs.map((s) => SongTile(song: s, onTap: () {})).toList()));
  }
}
