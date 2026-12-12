import 'package:equatable/equatable.dart';

/// Entidad de dominio; conserva la URI real para reproducir desde SD/USB.
class Song extends Equatable {
  const Song({
    required this.id,
    required this.title,
    required this.uri,
    this.artist = 'Desconocido',
    this.album = 'Desconocido',
    this.genre = 'Desconocido',
    this.durationMs = 0,
    this.track = 0,
    this.year,
    this.fileSize = 0,
    this.dateAdded = 0,
  });

  final int id;
  final String title;
  final String uri;
  final String artist;
  final String album;
  final String genre;
  final int durationMs;
  final int track;
  final int? year;
  final int fileSize;
  final int dateAdded;

  String get extension => uri.split('.').last.toUpperCase();
  Duration get duration => Duration(milliseconds: durationMs);

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'uri': uri,
        'artist': artist,
        'album': album,
        'genre': genre,
        'durationMs': durationMs,
        'track': track,
        'year': year,
        'fileSize': fileSize,
        'dateAdded': dateAdded,
      };

  factory Song.fromJson(Map<dynamic, dynamic> json) => Song(
        id: json['id'] as int? ?? 0,
        title: json['title'] as String? ?? 'Sin título',
        uri: json['uri'] as String? ?? '',
        artist: json['artist'] as String? ?? 'Desconocido',
        album: json['album'] as String? ?? 'Desconocido',
        genre: json['genre'] as String? ?? 'Desconocido',
        durationMs: json['durationMs'] as int? ?? 0,
        track: json['track'] as int? ?? 0,
        year: json['year'] as int?,
        fileSize: json['fileSize'] as int? ?? 0,
        dateAdded: json['dateAdded'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [id, uri];
}
