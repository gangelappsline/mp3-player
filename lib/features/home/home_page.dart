import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/song.dart';
import '../../services/library.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/song_actions_sheet.dart';
import '../../widgets/song_tile.dart';
import '../player/player_provider.dart';

/// Pantalla de inicio: explicación del permiso, resumen y últimas canciones.
class HomePage extends ConsumerWidget {
  const HomePage({super.key, required this.onNavigate});

  /// Cambia de tab en la navegación principal.
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    switch (library.status) {
      case LibraryStatus.unknown:
        return const Center(child: CircularProgressIndicator());
      case LibraryStatus.needsPermission:
        return const _PermissionCard();
      case LibraryStatus.error:
        return _ErrorView(onRetry: () => ref.read(libraryProvider.notifier).rescan());
      case LibraryStatus.ready:
        return _HomeContent(library: library, onNavigate: onNavigate);
    }
  }
}

class _HomeContent extends ConsumerWidget {
  const _HomeContent({required this.library, required this.onNavigate});

  final LibraryState library;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    final recent = library.songs.take(6).toList();

    void play(Song song) {
      final index = library.songs.indexOf(song);
      ref.read(playerProvider.notifier).playQueue(library.songs, startIndex: index < 0 ? 0 : index);
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(libraryProvider.notifier).rescan(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _LibraryCard(count: library.songs.length, onTap: () => onNavigate(1)),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(t.recentlyAdded,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              TextButton(onPressed: () => onNavigate(1), child: Text(t.library)),
            ],
          ),
          if (library.songs.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(t.noSongsBody, textAlign: TextAlign.center),
            ),
          for (final song in recent)
            SongTile(
              song: song,
              onTap: () => play(song),
              onLongPress: () => showSongActions(
                context,
                ref,
                song,
                onPlay: () => play(song),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            _Shortcut(icon: Icons.album_rounded, label: t.albums, onTap: () => onNavigate(1)),
            _Shortcut(icon: Icons.person_rounded, label: t.artists, onTap: () => onNavigate(1)),
            _Shortcut(icon: Icons.queue_music_rounded, label: t.playlists, onTap: () => onNavigate(3)),
            _Shortcut(icon: Icons.travel_explore_rounded, label: t.discover, onTap: () => onNavigate(2)),
          ]),
        ],
      ),
    );
  }
}

/// Tarjeta que pide el permiso de audio.
class _PermissionCard extends ConsumerWidget {
  const _PermissionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppStrings.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const BrandMark(size: 96),
          const SizedBox(height: 20),
          Text(t.permissionTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(t.permissionBody, textAlign: TextAlign.center),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => ref.read(libraryProvider.notifier).requestPermission(),
            icon: const Icon(Icons.folder_open_rounded),
            label: Text(t.grantPermission),
          ),
          const SizedBox(height: 10),
          // Si el permiso se denegó para siempre, el sistema exige concederlo
          // manualmente desde los ajustes de Android.
          TextButton(
            onPressed: openAppSettings,
            child: Text(t.openSettings),
          ),
        ]),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline_rounded, size: 56),
        const SizedBox(height: 12),
        Text(t.scanError, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton(onPressed: onRetry, child: Text(t.retry)),
      ]),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: AppTheme.brandGradient,
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.appName.toUpperCase(),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.onBrand,
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold,
                      )),
              const SizedBox(height: 10),
              Text(t.trackCount(count),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppTheme.onBrand,
                        fontWeight: FontWeight.w800,
                      )),
              const SizedBox(height: 4),
              Text(t.libraryIntro,
                  style: TextStyle(color: AppTheme.onBrand.withValues(alpha: .9))),
            ]),
          ),
          const Icon(Icons.graphic_eq_rounded, size: 48, color: AppTheme.onBrand),
        ]),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width - 42) / 2;
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
