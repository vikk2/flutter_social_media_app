import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:kaifinn_mobile/services/music_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled music fixtures parse', () async {
    final lib = await MusicService().getLibrary();

    expect(lib.albums.length, 12);
    expect(lib.khmerAlbums.length, 9);
    expect(lib.trendingSongs.length, 20);
    expect(lib.heroSlides.length, 4);
    expect(lib.albums.first.title, 'CALL ME IF YOU GET LOST');
  });

  test('every referenced artwork is bundled', () async {
    final lib = await MusicService().getLibrary();
    final paths = <String?>{
      ...lib.albums.map((a) => a.coverUrl),
      ...lib.khmerAlbums.map((a) => a.coverUrl),
      ...lib.trendingSongs.map((s) => s.coverUrl),
      ...lib.heroSlides.map((h) => h.image),
    }.whereType<String>().toSet();

    expect(paths, isNotEmpty);
    for (final path in paths) {
      // throws if the asset is missing from the bundle
      await rootBundle.load(path);
    }
  });

  test('duration formats as m:ss', () {
    expect(formatDuration(195), '3:15');
    expect(formatDuration(60), '1:00');
    expect(formatDuration(5), '0:05');
  });
}
