import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/audio_repository.dart';
import '../domain/library_repository.dart';
import '../domain/song.dart';

final audioRepositoryProvider = Provider<LibraryRepository>((ref) => AudioRepository());

final libraryProvider = StateNotifierProvider<LibraryController, LibraryState>(
  (ref) => LibraryController(ref),
);

class LibraryState {
  const LibraryState({this.songs = const [], this.loading = false, this.permissionGranted = false, this.error});
  final List<Song> songs;
  final bool loading;
  final bool permissionGranted;
  final String? error;
  LibraryState copyWith({List<Song>? songs, bool? loading, bool? permissionGranted, String? error, bool clearError = false}) =>
      LibraryState(songs: songs ?? this.songs, loading: loading ?? this.loading,
        permissionGranted: permissionGranted ?? this.permissionGranted,
        error: clearError ? null : error ?? this.error);
}

class LibraryController extends StateNotifier<LibraryState> {
  LibraryController(this._ref) : super(const LibraryState());
  final Ref _ref;
  bool _started = false;

  Future<void> initialize() async {
    if (_started) return;
    _started = true;
    final repository = _ref.read(audioRepositoryProvider);
    final cached = await repository.getCachedSongs();
    final prefs = await SharedPreferences.getInstance();
    final minimumMs = ((prefs.getDouble('minimum_seconds') ?? 0) * 1000).round();
    final visibleCached = cached.where((song) => song.durationMs >= minimumMs).toList(growable: false);
    if (visibleCached.isNotEmpty) state = state.copyWith(songs: visibleCached);
    final granted = await repository.hasAudioPermission();
    state = state.copyWith(permissionGranted: granted);
    if (granted) await scan();
  }

  Future<void> requestPermission() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final allowed = await _ref.read(audioRepositoryProvider).requestAudioPermission();
      state = state.copyWith(permissionGranted: allowed, loading: false,
          error: allowed ? null : 'permission_denied', clearError: allowed);
      if (allowed) await scan();
    } catch (_) {
      state = state.copyWith(loading: false, error: 'permission_error');
    }
  }

  Future<void> scan() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final songs = await _ref.read(audioRepositoryProvider).scan();
      final prefs = await SharedPreferences.getInstance();
      final minimumMs = ((prefs.getDouble('minimum_seconds') ?? 0) * 1000).round();
      final visible = songs.where((song) => song.durationMs >= minimumMs).toList(growable: false);
      state = state.copyWith(songs: visible, loading: false, permissionGranted: true);
    } catch (error) {
      state = state.copyWith(loading: false, error: error.toString());
    }
  }
}
