import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audio/player_handler.dart';

final playerHandlerProvider = Provider<PlayerHandler>((ref) => throw UnimplementedError());
final playbackStateProvider = StreamProvider<PlaybackState>((ref) => ref.watch(playerHandlerProvider).playbackState);
final currentMediaProvider = StreamProvider<MediaItem?>((ref) => ref.watch(playerHandlerProvider).mediaItem);
