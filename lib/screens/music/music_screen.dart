import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/music.dart';
import 'package:kaifinn_mobile/screens/music/album_sheet.dart';
import 'package:kaifinn_mobile/screens/music/music_search_screen.dart';
import 'package:kaifinn_mobile/services/music_player.dart';
import 'package:kaifinn_mobile/services/music_service.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const Color _kBrandBlue = Color(0xFF00003C);

// Fallback tiles for artwork that hasn't been added yet — picked from the id so
// the same album always gets the same colours, like the web page does.
const List<List<Color>> _coverGradients = [
  [Color(0xFF8B5CF6), Color(0xFF4F46E5)],
  [Color(0xFFFB7185), Color(0xFFDB2777)],
  [Color(0xFFFBBF24), Color(0xFFEA580C)],
  [Color(0xFF34D399), Color(0xFF0D9488)],
  [Color(0xFF38BDF8), Color(0xFF2563EB)],
  [Color(0xFFE879F9), Color(0xFF9333EA)],
];

List<Color> _gradientFor(int id) =>
    _coverGradients[id % _coverGradients.length];

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final PageController _heroController = PageController();

  // Snaps a whole column at a time; the leftover 10% lets the next one peek.
  final PageController _trendingController = PageController(
    viewportFraction: 0.9,
  );

  MusicLibrary? library;
  bool isLoading = true;
  int activeSlide = 0;

  @override
  void initState() {
    super.initState();
    // the song rows show which track is loaded, so they follow the player
    MusicPlayer.instance.addListener(_onPlayerChanged);
    _loadLibrary();
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    MusicPlayer.instance.removeListener(_onPlayerChanged);
    _heroController.dispose();
    _trendingController.dispose();
    super.dispose();
  }

  Future<void> _loadLibrary() async {
    final result = await MusicService().getLibrary();
    if (!mounted) return;
    setState(() {
      library = result;
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = library;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            const UserAvatar(radius: 22),
            const SizedBox(width: 10),
            Text(
              'Music',
              style: GoogleFonts.merriweatherSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedSearch01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            tooltip: 'Search music',
            // Nothing to search until the library is in — the search screen
            // filters the payload this one is holding.
            onPressed: data == null
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MusicSearchScreen(library: data),
                    ),
                  ),
          ),
        ],
      ),
      body: isLoading || data == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.only(
                top: kScreenTopGap,
                bottom: bottomContentGap(context),
              ),
              children: [
                _hero(data.heroSlides),
                const SizedBox(height: 24),
                _albumRail('Best Khmer Albums', data.khmerAlbums),
                const SizedBox(height: 24),
                _albumRail('Best Albums', data.albums),
                const SizedBox(height: 24),
                _trendingRail(data.trendingSongs),
              ],
            ),
    );
  }

  Widget _sectionHeading(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Text(title, style: sectionHeading()),
    );
  }

  /// Swipeable banner rail with the dot indicator the web page has.
  Widget _hero(List<HeroSlide> slides) {
    if (slides.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 220,
          child: Stack(
            children: [
              PageView.builder(
                controller: _heroController,
                itemCount: slides.length,
                onPageChanged: (index) => setState(() => activeSlide = index),
                itemBuilder: (context, index) => _heroSlide(slides[index]),
              ),
              // dots sit top-right, clear of the copy in the bottom-left
              Positioned(
                top: 14,
                right: 14,
                child: Row(
                  children: [
                    for (int i = 0; i < slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(left: 5),
                        height: 6,
                        width: activeSlide == i ? 20 : 6,
                        decoration: BoxDecoration(
                          color: activeSlide == i
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroSlide(HeroSlide slide) {
    final image = slide.image;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (image != null && image.isNotEmpty)
          Image.asset(
            image,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                const ColoredBox(color: _kBrandBlue),
          )
        else
          const ColoredBox(color: _kBrandBlue),
        // bottom-up scrim keeps the copy legible over any banner
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              stops: const [0.0, 0.55, 1.0],
              colors: [
                Colors.black.withValues(alpha: 0.85),
                Colors.black.withValues(alpha: 0.40),
                Colors.transparent,
              ],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                slide.kicker.toUpperCase(),
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                slide.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                slide.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _albumRail(String title, List<Album> albums) {
    if (albums.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(title),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: albums.length,
            separatorBuilder: (context, index) => const SizedBox(width: 14),
            itemBuilder: (context, index) => _albumCard(albums[index]),
          ),
        ),
      ],
    );
  }

  /// Tapping an album opens its tracklist; playing from there queues the whole
  /// record.
  void _openAlbum(Album album) {
    showAlbumSheet(
      context,
      album: album,
      trending: library?.trendingSongs ?? const [],
    );
  }

  Widget _albumCard(Album album) {
    return GestureDetector(
      onTap: () => _openAlbum(album),
      child: SizedBox(
        width: 140,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 140,
                height: 140,
                child: _cover(album.coverUrl, album.id),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              album.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (album.artist != null)
              Text(
                album.artist!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(fontSize: 12, color: kTextMuted),
              ),
          ],
        ),
      ),
    );
  }

  /// Artwork if we have it, otherwise the deterministic gradient tile.
  Widget _cover(String? url, int id) {
    if (url != null && url.isNotEmpty) {
      return Image.asset(
        url,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _gradientCover(id),
      );
    }
    return _gradientCover(id);
  }

  Widget _gradientCover(int id) {
    final colors = _gradientFor(id);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedMusicNote01,
          color: Colors.white.withValues(alpha: 0.9),
          size: 32,
          strokeWidth: 1.6,
        ),
      ),
    );
  }

  // Four songs stacked per column, columns scrolling sideways.
  static const int _songsPerColumn = 4;
  static const double _songTileHeight = 64;
  static const double _songTileGap = 8;

  Widget _trendingRail(List<Song> songs) {
    if (songs.isEmpty) return const SizedBox.shrink();

    final columns = <List<Song>>[];
    for (var i = 0; i < songs.length; i += _songsPerColumn) {
      final end = (i + _songsPerColumn).clamp(0, songs.length);
      columns.add(songs.sublist(i, end));
    }

    final railHeight =
        _songsPerColumn * _songTileHeight +
        (_songsPerColumn - 1) * _songTileGap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Trending songs'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: railHeight,
            child: PageView.builder(
              controller: _trendingController,
              padEnds: false,
              itemCount: columns.length,
              itemBuilder: (context, index) {
                final column = columns[index];

                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    children: [
                      for (int i = 0; i < column.length; i++) ...[
                        if (i > 0) const SizedBox(height: _songTileGap),
                        SizedBox(
                          height: _songTileHeight,
                          child: _songCard(column[i]),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// The whole list rides along as the queue, so next and previous walk the
  /// trending run rather than stopping at the one song you tapped.
  void _playSong(Song song) {
    MusicPlayer.instance.play(song, queue: library?.trendingSongs);
  }

  Widget _songCard(Song song) {
    final player = MusicPlayer.instance;
    final isCurrent = player.isCurrent(song);
    final failed = player.failedId == song.id;

    return GestureDetector(
      onTap: () => _playSong(song),
      child: Container(
        // width comes from the column it sits in
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent ? const Color(0xFF00003C) : Colors.grey.shade200,
            width: isCurrent ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            // the artwork carries the control, the way the web's rows do: a
            // scrim on the loaded track, nothing on the rest
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: _cover(song.coverUrl, song.id),
                  ),
                ),
                if (isCurrent)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        player.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (failed)
                    Text(
                      'No audio file yet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: const Color(0xFFE53935),
                      ),
                    )
                  else if (song.artist != null)
                    Text(
                      song.artist!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: kTextMuted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatDuration(song.durationSeconds),
              style: GoogleFonts.poppins(fontSize: 12, color: kTextFaint),
            ),
          ],
        ),
      ),
    );
  }
}
