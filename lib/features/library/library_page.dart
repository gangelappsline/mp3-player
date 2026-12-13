import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../data/song.dart';
import '../../services/library.dart';
import '../../widgets/song_actions_sheet.dart';
import '../../widgets/song_tile.dart';
import '../player/player_provider.dart';

/// Pestañas dentro de la biblioteca.
enum LibraryTab { songs, albums, artists }

/// Biblioteca con búsqueda por texto y agrupación por álbum o artista.
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final _searchController = TextEditingController();
  LibraryTab _tab = LibraryTab.songs;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final library = ref.watch(libraryProvider);

    // Estados que ocupan la pantalla completa (sin búsqueda ni pestañas).
    if (library.status == LibraryStatus.needsPermission) {
      return _CenteredMessage(
        message: t.permissionBody,
        action: t.grantPermission,
        onAction: () => ref.read(libraryProvider.notifier).requestPermission(),
      );
    }
    if (library.status == LibraryStatus.error) {
      return _CenteredMessage(
        message: t.scanError,
        action: t.retry,
        onAction: () => ref.read(libraryProvider.notifier).rescan(),
      );
    }

    final matches = _matches(library.songs);
    final showProgress = library.scanning && library.songs.isEmpty;

    return Column(children: [
      _SearchField(
        controller: _searchController,
        hint: t.searchHint,
        onChanged: (value) => setState(() => _query = value),
      ),
      _TabChips(
        tab: _tab,
        onChanged: (tab) => setState(() => _tab = tab),
      ),
      Expanded(
        child: showProgress
            ? const Center(child: CircularProgressIndicator())
            : _buildBody(matches),
      ),
    ]);
  }

  Widget _buildBody(List<Song> songs) {
    final t = AppStrings.of(context);
    if (songs.isEmpty) {
      return Center(child: Text(_query.isEmpty ? t.noSongsBody : t.noMatches));
    }
    if (_tab == LibraryTab.songs) {
      return _SongList(songs: songs);
    }
    final groups = _group(songs);
    return ListView.builder(
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final group = groups[index];
        return ListTile(
          leading: CircleAvatar(
            child: Icon(_tab == LibraryTab.albums ? Icons.album : Icons.person),
          ),
          title: Text(group.name),
          subtitle: Text('${group.songs.length} ${t.songs}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .7,
                child: Column(children: [
                  ListTile(title: Text(group.name, style: Theme.of(context).textTheme.titleLarge)),
                  Expanded(child: _SongList(songs: group.songs)),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Song> _matches(List<Song> songs) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return songs;
    return songs
        .where((s) => '${s.title} ${s.artist} ${s.album}'.toLowerCase().contains(query))
        .toList(growable: false);
  }

  List<_SongGroup> _group(List<Song> songs) {
    final byName = <String, List<Song>>{};
    for (final song in songs) {
      final key = _tab == LibraryTab.albums ? song.album : song.artist;
      (byName[key] ??= []).add(song);
    }
    final names = byName.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return [for (final name in names) _SongGroup(name, byName[name]!)];
  }
}

/// Lista de canciones que arranca la cola al tocar una pista.
class _SongList extends ConsumerWidget {
  const _SongList({required this.songs});

  final List<Song> songs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.builder(
      itemCount: songs.length,
      itemBuilder: (context, index) => SongTile(
        song: songs[index],
        onTap: () => ref.read(playerProvider.notifier).playQueue(songs, startIndex: index),
        // Mantener pulsada una fila abre las acciones (cola, favoritos, listas).
        onLongPress: () => showSongActions(
          context,
          ref,
          songs[index],
          onPlay: () => ref
              .read(playerProvider.notifier)
              .playQueue(songs, startIndex: index),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded),
          hintText: hint,
          filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
      ),
    );
  }
}

class _TabChips extends StatelessWidget {
  const _TabChips({required this.tab, required this.onChanged});

  final LibraryTab tab;
  final ValueChanged<LibraryTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final labels = {
      LibraryTab.songs: t.allSongs,
      LibraryTab.albums: t.albums,
      LibraryTab.artists: t.artists,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final entry in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: tab == entry.key,
                onSelected: (_) => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

/// Mensaje centrado con un botón (permiso pendiente o error de escaneo).
class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({
    required this.message,
    required this.action,
    required this.onAction,
  });

  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(action)),
        ]),
      ),
    );
  }
}

class _SongGroup {
  const _SongGroup(this.name, this.songs);

  final String name;
  final List<Song> songs;
}
