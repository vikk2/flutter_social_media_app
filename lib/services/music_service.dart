import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:kaifinn_mobile/models/music.dart';

/// TEMPORARY: reads the same static fixtures the web app uses
/// (web/app/composables/useMusic.ts) from assets/data/music.json.
/// Swap for api calls once internal/mobile/music/route.go exists.
class MusicService {
  static const String _assetPath = 'assets/data/music.json';

  static MusicLibrary? _cache;

  Future<MusicLibrary> getLibrary() async {
    final cached = _cache;
    if (cached != null) return cached;

    final raw = await rootBundle.loadString(_assetPath);
    final library = MusicLibrary.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );

    _cache = library;
    return library;
  }
}

/// PLACEHOLDER TRACK LISTINGS, mirroring albumTracks() in the web's
/// useMusic.ts — no per-album listing was ever supplied.
///
/// An album collects whatever trending songs name it, then pads out to 6-9 rows
/// with invented titles, deterministic off the album id so the same album always
/// reads the same. Delete the padding once a real endpoint exists; only a couple
/// of albums have genuine rows today.
const List<String> _placeholderTitles = [
  'Intro',
  'Golden Hour',
  'Rewind',
  'Static',
  'Nightcall',
  'Paper Planes',
  'Slow Motion',
  'Afterglow',
  'Held Together',
  'Outro',
];

List<Song> albumTracks(Album album, List<Song> trending) {
  final real = trending
      .where((s) => (s.album ?? '').toLowerCase() == album.title.toLowerCase())
      .toList();

  final count = 6 + (album.id % 4);
  final padded = <Song>[...real];

  for (var i = real.length; i < count; i++) {
    padded.add(
      Song(
        // room above the fixture ids, so nothing collides in the player queue
        id: 10000 + album.id * 100 + i,
        title: _placeholderTitles[(album.id + i) % _placeholderTitles.length],
        artist: album.artist,
        album: album.title,
        durationSeconds: 150 + ((album.id * 17 + i * 29) % 130),
        coverUrl: album.coverUrl,
        // invented tracks have no file, and say so when tapped
        audioUrl: null,
      ),
    );
  }

  return padded;
}

String formatDuration(int seconds) {
  final mins = seconds ~/ 60;
  final secs = seconds % 60;
  return '$mins:${secs.toString().padLeft(2, '0')}';
}
