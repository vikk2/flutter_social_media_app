class Album {
  final int id;
  final String title;
  final String? artist;
  final String? coverUrl;

  Album({required this.id, required this.title, this.artist, this.coverUrl});

  factory Album.fromJson(Map<String, dynamic> json) {
    return Album(
      id: json['id'],
      title: json['title'] ?? '',
      artist: json['artist'],
      coverUrl: json['cover_url'],
    );
  }
}

class Song {
  final int id;
  final String title;
  final String? artist;
  final String? album;
  final int durationSeconds;
  final String? coverUrl;

  /// Bundled asset path, or null when this track has no audio — most of the
  /// library, since only four files were supplied. A null here is what the row
  /// reports as "No audio file yet" rather than failing silently.
  final String? audioUrl;

  Song({
    required this.id,
    required this.title,
    this.artist,
    this.album,
    required this.durationSeconds,
    this.coverUrl,
    this.audioUrl,
  });

  factory Song.fromJson(Map<String, dynamic> json) {
    return Song(
      id: json['id'],
      title: json['title'] ?? '',
      artist: json['artist'],
      album: json['album'],
      durationSeconds: json['duration_seconds'] ?? 0,
      coverUrl: json['cover_url'],
      audioUrl: json['audio_url'],
    );
  }
}

class HeroSlide {
  final String? image;
  final String kicker;
  final String title;
  final String description;

  HeroSlide({
    this.image,
    required this.kicker,
    required this.title,
    required this.description,
  });

  factory HeroSlide.fromJson(Map<String, dynamic> json) {
    return HeroSlide(
      image: json['image'],
      kicker: json['kicker'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
    );
  }
}

/// Everything the music screen needs, loaded in one go.
class MusicLibrary {
  final List<Album> albums;
  final List<Album> khmerAlbums;
  final List<Song> trendingSongs;
  final List<HeroSlide> heroSlides;

  MusicLibrary({
    required this.albums,
    required this.khmerAlbums,
    required this.trendingSongs,
    required this.heroSlides,
  });

  factory MusicLibrary.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) parse) =>
        ((json[key] ?? []) as List).map((e) => parse(e)).toList();

    return MusicLibrary(
      albums: list('albums', Album.fromJson),
      khmerAlbums: list('khmerAlbums', Album.fromJson),
      trendingSongs: list('trendingSongs', Song.fromJson),
      heroSlides: list('heroSlides', HeroSlide.fromJson),
    );
  }
}
