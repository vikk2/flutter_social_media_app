import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/music.dart';
import 'package:kaifinn_mobile/screens/music/album_sheet.dart';
import 'package:kaifinn_mobile/services/music_player.dart';

const Color _kBrandBlue = Color(0xFF00003C);

// Same fallback tiles the music screen uses, picked from the id so a record
// keeps the same colours wherever it appears.
const List<List<Color>> _coverGradients = [
  [Color(0xFF8B5CF6), Color(0xFF4F46E5)],
  [Color(0xFFFB7185), Color(0xFFDB2777)],
  [Color(0xFFFBBF24), Color(0xFFEA580C)],
  [Color(0xFF34D399), Color(0xFF0D9488)],
  [Color(0xFF38BDF8), Color(0xFF2563EB)],
  [Color(0xFFE879F9), Color(0xFF9333EA)],
];

/// Find a song or an album in the library.
///
/// Filters what the music screen has already loaded rather than asking the
/// API: `/music` returns the whole library in one payload and has no query of
/// its own, so there is nothing to send a search term to. That also makes this
/// instant — no debounce, no spinner.
class MusicSearchScreen extends StatefulWidget {
  final MusicLibrary library;

  const MusicSearchScreen({required this.library, super.key});

  @override
  State<MusicSearchScreen> createState() => _MusicSearchScreenState();
}

class _MusicSearchScreenState extends State<MusicSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    // The rows show which track is loaded and whether it is playing, so they
    // have to be rebuilt when that changes under them.
    MusicPlayer.instance.addListener(_onPlayerChanged);
  }

  @override
  void dispose() {
    MusicPlayer.instance.removeListener(_onPlayerChanged);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  String get _query => _controller.text.trim().toLowerCase();

  /// Both album lists as one, since a search doesn't care which rail a record
  /// happened to be filed under.
  List<Album> get _albums => [
    ...widget.library.albums,
    ...widget.library.khmerAlbums,
  ];

  List<Song> get _songResults {
    final query = _query;
    if (query.isEmpty) return const [];

    // Title, artist or album: any of the three is what someone half remembers
    // when they go looking for a track.
    return widget.library.trendingSongs
        .where(
          (song) =>
              song.title.toLowerCase().contains(query) ||
              (song.artist ?? '').toLowerCase().contains(query) ||
              (song.album ?? '').toLowerCase().contains(query),
        )
        .toList();
  }

  List<Album> get _albumResults {
    final query = _query;
    if (query.isEmpty) return const [];

    return _albums
        .where(
          (album) =>
              album.title.toLowerCase().contains(query) ||
              (album.artist ?? '').toLowerCase().contains(query),
        )
        .toList();
  }

  /// The results ride along as the queue, so next and previous walk what the
  /// search found rather than stopping at the one song tapped.
  void _play(Song song) {
    MusicPlayer.instance.play(song, queue: _songResults);
  }

  void _openAlbum(Album album) {
    _focus.unfocus();
    showAlbumSheet(
      context,
      album: album,
      trending: widget.library.trendingSongs,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kNeuSurface,
      appBar: AppBar(
        backgroundColor: kNeuSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            strokeWidth: 1.8,
            color: Colors.black87,
          ),
          tooltip: 'Back',
        ),
        title: _field(),
        // The field is the title, so it keeps the room the actions would take.
        actions: const [SizedBox(width: 16)],
      ),
      body: _body(),
    );
  }

  /// The same carved box the people and course searches use, so the three read
  /// as one feature reached from three places.
  Widget _field() {
    return NeuInset(
      radius: 22,
      depth: 5,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedSearch01,
            strokeWidth: 1.8,
            size: 18,
            color: kTextFaint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _focus.unfocus(),
              cursorColor: _kBrandBlue,
              style: GoogleFonts.poppins(fontSize: 15, color: Colors.black87),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: 'Songs, artists, albums',
                hintStyle: GoogleFonts.poppins(fontSize: 15, color: kTextFaint),
              ),
            ),
          ),
          if (_controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _controller.clear();
                _focus.requestFocus();
              },
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.close, size: 18, color: kTextFaint),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_query.isEmpty) {
      return _message(
        'Search the library',
        detail: 'Find a track by its title, its artist or the album it is on.',
      );
    }

    final songs = _songResults;
    final albums = _albumResults;

    if (songs.isEmpty && albums.isEmpty) {
      return _message(
        'Nothing found',
        detail: 'No songs or albums matching “${_controller.text.trim()}”.',
      );
    }

    // Songs first: a search here is nearly always for something to play, and
    // an album is a longer way round to the same thing.
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (songs.isNotEmpty) ...[
          _sectionTitle('Songs', songs.length),
          const SizedBox(height: 10),
          for (final song in songs) ...[
            _songRow(song),
            const SizedBox(height: 10),
          ],
        ],
        if (albums.isNotEmpty) ...[
          if (songs.isNotEmpty) const SizedBox(height: 14),
          _sectionTitle('Albums', albums.length),
          const SizedBox(height: 10),
          for (final album in albums) ...[
            _albumRow(album),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  Widget _sectionTitle(String label, int count) {
    return Row(
      children: [
        Text(label, style: sectionHeading(fontSize: 16)),
        const SizedBox(width: 8),
        Text(
          '$count',
          style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
        ),
      ],
    );
  }

  /// One track. The loaded one wears a scrim and a transport glyph on its
  /// artwork, the same way the trending rail marks it.
  Widget _songRow(Song song) {
    final player = MusicPlayer.instance;
    final isCurrent = player.isCurrent(song);
    final failed = player.failedId == song.id;

    return _row(
      onTap: () => _play(song),
      highlighted: isCurrent,
      leading: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 52,
              height: 52,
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
                  size: 24,
                ),
              ),
            ),
        ],
      ),
      title: song.title,
      // What the row can tell you about the track, in the order it matters:
      // a track with no audio behind it says so, because tapping it is
      // otherwise a tap that appears to do nothing.
      subtitle: failed
          ? 'Could not play this track'
          : song.audioUrl == null
          ? 'No audio file yet'
          : [song.artist, song.album].whereType<String>().join(' · '),
      subtitleColor: failed ? const Color(0xFFE53935) : kTextMuted,
      trailing: Text(
        _duration(song.durationSeconds),
        style: GoogleFonts.poppins(fontSize: 12, color: kTextFaint),
      ),
    );
  }

  Widget _albumRow(Album album) {
    return _row(
      onTap: () => _openAlbum(album),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 52,
          height: 52,
          child: _cover(album.coverUrl, album.id),
        ),
      ),
      title: album.title,
      subtitle: album.artist ?? 'Album',
      trailing: const Icon(Icons.chevron_right, size: 20, color: kTextFaint),
    );
  }

  /// The shell both result kinds share: a panel standing off the surface, the
  /// same relief the settings rows use.
  Widget _row({
    required VoidCallback onTap,
    required Widget leading,
    required String title,
    required String subtitle,
    required Widget trailing,
    Color subtitleColor = kTextMuted,
    bool highlighted = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: kNeuSurface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: neuExtruded(distance: 4, blur: 10),
          // The playing track is outlined rather than recoloured — the fill is
          // what makes it a neumorphic panel at all.
          border: highlighted
              ? Border.all(color: _kBrandBlue, width: 1.4)
              : null,
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: highlighted ? _kBrandBlue : Colors.black87,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: subtitleColor,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }

  String _duration(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }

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
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _coverGradients[id.abs() % _coverGradients.length],
        ),
      ),
      child: Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedMusicNote01,
          color: Colors.white.withValues(alpha: 0.9),
          size: 22,
          strokeWidth: 1.6,
        ),
      ),
    );
  }

  /// The prompt before a search, and the shrug after one that found nothing.
  Widget _message(String title, {required String detail}) {
    return Align(
      alignment: const Alignment(0, -0.4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/music-3dicon.png',
              width: 150,
              // The source runs several thousand pixels wide — decoding it
              // whole to paint 200 costs far more memory than the picture.
              cacheWidth: 600,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
            ),
          ],
        ),
      ),
    );
  }
}
