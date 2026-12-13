import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/song.dart';
import '../../services/catalog.dart';
import '../../services/downloads.dart';
import '../../services/library.dart';
import '../player/player_provider.dart';

/// Búsqueda de música **con licencia libre** (Internet Archive) y descarga al
/// teléfono: al terminar, la pista se puede reproducir como cualquier otra.
///
/// No se descarga audio de YouTube ni de Spotify: sus términos de servicio y la
/// ley de derechos de autor no lo permiten (ver README, sección «Descubrir»).
class DiscoverPage extends ConsumerStatefulWidget {
  const DiscoverPage({super.key});

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage>
    with AutomaticKeepAliveClientMixin {
  final _controller = TextEditingController();
  List<CatalogTrack> _results = const [];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  String _lastQuery = '';

  // Mantiene los resultados al cambiar de pestaña.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search([String? text]) async {
    final query = (text ?? _controller.text).trim();
    if (query.isEmpty || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _searched = true;
      _lastQuery = query;
    });
    try {
      final results = await ref.read(archiveCatalogProvider).search(query);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } on CatalogException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _results = const [];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = AppStrings.of(context);
    final downloads = ref.watch(downloadsProvider);
    // Pistas del catálogo que ya están en el teléfono (por título + artista).
    final librarySongs = ref.watch(libraryProvider).songs;
    final downloader = ref.read(libraryDownloaderProvider);
    final ownedSongs = <String, Song>{};
    for (final track in _results) {
      final song = downloader.findInLibrary(librarySongs, track);
      if (song != null) ownedSongs[track.id] = song;
    }

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: TextField(
          controller: _controller,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: t.discoverSearchHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      if (!_searched)
        Expanded(child: _DiscoverIntro(onSuggestion: _useSuggestion))
      else
        ..._body(t, downloads, ownedSongs),
    ]);
  }

  List<Widget> _body(
    AppStrings t,
    Map<String, DownloadState> downloads,
    Map<String, Song> ownedSongs,
  ) {
    if (_error != null) {
      return [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off_rounded, size: 52),
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => _search(_lastQuery),
                  child: Text(t.retry),
                ),
              ]),
            ),
          ),
        ),
      ];
    }

    if (_loading && _results.isEmpty) {
      return const [
        Expanded(child: Center(child: CircularProgressIndicator())),
      ];
    }

    if (_results.isEmpty) {
      return [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.travel_explore_rounded, size: 52),
                const SizedBox(height: 12),
                Text(t.discoverEmpty, textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
      ];
    }

    return [
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          itemCount: _results.length,
          itemBuilder: (context, index) {
            final track = _results[index];
            final state = downloads[track.id];
            final owned = ownedSongs[track.id];
            return _TrackCard(
              track: track,
              state: state,
              alreadyOwned: owned != null,
              onDownload: () => _download(track),
              onPlay: () => _play(track, state, owned),
            );
          },
        ),
      ),
    ];
  }

  void _useSuggestion(String suggestion) {
    _controller.text = suggestion;
    _search(suggestion);
  }

  Future<void> _download(CatalogTrack track) async {
    final result = await ref.read(downloadsProvider.notifier).download(track);
    if (!mounted) return;

    if (result.status == DownloadStatus.failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'Error')),
      );
      return;
    }

    // La descarga ya quedó en el índice local de la biblioteca; se reescanear
    // también para recoger lo que MediaStore haya podido indexar.
    ref.read(libraryProvider.notifier).refreshDownloads();
    if (ref.read(libraryProvider).status == LibraryStatus.ready) {
      await ref.read(libraryProvider.notifier).rescan();
    }
    if (!mounted) return;

    final t = AppStrings.of(context);
    final song = result.song;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t.discoverDownloaded),
        action: song == null
            ? null
            : SnackBarAction(
                label: t.playNow,
                onPressed: () => _playTrack(song),
              ),
      ),
    );
  }

  /// Reproduce la pista si ya está en el teléfono; si no, la descarga primero.
  void _play(CatalogTrack track, DownloadState? state, Song? owned) {
    final song = owned ?? state?.song;
    if (song != null) {
      _playTrack(song);
    } else {
      _download(track);
    }
  }

  void _playTrack(Song song) =>
      ref.read(playerProvider.notifier).playQueue([song]);
}

/// Texto de introducción cuando todavía no se ha buscado nada.
class _DiscoverIntro extends StatelessWidget {
  const _DiscoverIntro({required this.onSuggestion});

  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    return ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          const SizedBox(height: 12),
          Center(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.travel_explore_rounded,
                  size: 48, color: AppTheme.onBrand),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            t.discoverIntroTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(t.discoverIntroBody, textAlign: TextAlign.center),
          const SizedBox(height: 22),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.verified_rounded, size: 20, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t.discoverLegalTitle,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  t.discoverLegalBody,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          Text(t.tryThese, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final suggestion in t.discoverSuggestions)
              ActionChip(
                avatar: const Icon(Icons.search_rounded, size: 16),
                label: Text(suggestion),
                onPressed: () => onSuggestion(suggestion),
              ),
          ]),
        ],
      );
  }
}

/// Fila de resultado: carátula, metadatos, licencia y botón de descarga.
class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.track,
    required this.state,
    required this.alreadyOwned,
    required this.onDownload,
    required this.onPlay,
  });

  final CatalogTrack track;
  final DownloadState? state;
  final bool alreadyOwned;
  final VoidCallback onDownload;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    final downloading = state?.active ?? false;
    final done = alreadyOwned || state?.status == DownloadStatus.done;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: downloading ? null : onPlay,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.music_note_rounded, color: AppTheme.onBrand),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  track.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  track.creator,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  _Badge(
                    icon: Icons.copyright_rounded,
                    label: track.license,
                    color: colors.primary,
                  ),
                  if (track.durationMs > 0)
                    _Badge(
                      icon: Icons.schedule_rounded,
                      label: formatDuration(track.durationMs),
                      color: colors.onSurfaceVariant,
                    ),
                ]),
                if (downloading) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 5,
                      value: (state!.progress >= 0) ? state!.progress : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _progressLabel(t),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
                if (state?.status == DownloadStatus.failed) ...[
                  const SizedBox(height: 6),
                  Text(
                    state!.message ?? '',
                    style: TextStyle(fontSize: 11, color: colors.error),
                  ),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            _TrailingAction(
              downloading: downloading,
              done: done,
              failed: state?.status == DownloadStatus.failed,
              onDownload: onDownload,
              onPlay: onPlay,
            ),
          ]),
        ),
      ),
    );
  }

  String _progressLabel(AppStrings t) {
    final state = this.state;
    if (state == null) return '${t.discoverDownloading}…';
    if (state.status == DownloadStatus.saving) return t.discoverSaving;
    if (state.progress < 0) return t.discoverDownloading;
    return '${(state.progress * 100).round()}% · ${_mb(state.receivedBytes)} / ${_mb(state.totalBytes)}';
  }

  String _mb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class _TrailingAction extends StatelessWidget {
  const _TrailingAction({
    required this.downloading,
    required this.done,
    required this.failed,
    required this.onDownload,
    required this.onPlay,
  });

  final bool downloading;
  final bool done;
  final bool failed;
  final VoidCallback onDownload;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    if (downloading) {
      return const SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (done) {
      return IconButton.filledTonal(
        tooltip: t.playNow,
        onPressed: onPlay,
        icon: const Icon(Icons.play_arrow_rounded),
      );
    }
    return IconButton.filled(
      tooltip: failed ? t.retry : t.discoverDownload,
      onPressed: onDownload,
      icon: Icon(failed ? Icons.refresh_rounded : Icons.download_rounded),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
        ),
      ]),
    );
  }
}
