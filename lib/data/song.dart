/// Una pista de audio indexada por Android (MediaStore).
///
/// Es el único modelo de datos de la app: biblioteca, cola, favoritos y listas
/// usan [Song]. Si necesitas otro campo, se añade aquí y en `fromJson`.
class Song {
  const Song({
    required this.id,
    required this.title,
    required this.uri,
    this.artist = 'Desconocido',
    this.album = 'Desconocido',
    this.durationMs = 0,
    this.track = 0,
    this.dateAdded = 0,
  });

  /// Identificador interno de MediaStore. Favoritos y listas guardan este id.
  final int id;

  final String title;
  final String artist;
  final String album;

  /// URI reproducible que entrega MediaStore (`content://…`).
  final String uri;

  final int durationMs;
  final int track;
  final int dateAdded;

  Duration get duration => Duration(milliseconds: durationMs);

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'uri': uri,
        'durationMs': durationMs,
        'track': track,
        'dateAdded': dateAdded,
      };

  /// Lee una entrada del caché. Los campos ausentes toman valores neutros para
  /// que una caché antigua nunca rompa el arranque.
  factory Song.fromJson(Map<dynamic, dynamic> json) => Song(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title'] as String? ?? 'Sin título',
        artist: json['artist'] as String? ?? 'Desconocido',
        album: json['album'] as String? ?? 'Desconocido',
        uri: json['uri'] as String? ?? '',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        track: (json['track'] as num?)?.toInt() ?? 0,
        dateAdded: (json['dateAdded'] as num?)?.toInt() ?? 0,
      );

  @override
  bool operator ==(Object other) =>
      other is Song && other.id == id && other.uri == uri;

  @override
  int get hashCode => Object.hash(id, uri);

  @override
  String toString() => 'Song($id, $title)';
}
