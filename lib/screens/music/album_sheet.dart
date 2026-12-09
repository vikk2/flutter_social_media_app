import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/album_color.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/models/music.dart';
import 'package:kaifinn_mobile/services/music_player.dart';
import 'package:kaifinn_mobile/services/music_service.dart';
import 'package:kaifinn_mobile/widgets/common/marquee_text.dart';
import 'package:kaifinn_mobile/widgets/music/track_artwork.dart';

/// An album's tracklist — the mobile shape of the web's AlbumModal.
///
/// A draggable sheet rather than a screen: it is a peek at what is on the
/// record, and swiping it away should cost nothing.
///
/// Tapping any row queues THE WHOLE ALBUM, so next and previous walk the
/// tracklist rather than stopping at the one song tapped.
Future<void> showAlbumSheet(
  BuildContext context, {
  required Album album,
  required List<Song> trending,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: kNeuSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _AlbumSheet(album: album, trending: trending),
  );
}

class _AlbumSheet extends StatefulWidget {
  const _AlbumSheet({required this.album, required this.trending});

  final Album album;
  final List<Song> trending;

  @override
  State<_AlbumSheet> createState() => _AlbumSheetState();
}

class _AlbumSheetState extends State<_AlbumSheet> {
  late final List<Song> _tracks = albumTracks(widget.album, widget.trending);
  final MusicPlayer _player = MusicPlayer.instance;

  /// The colour read off the cover. Null until it lands — and for an album with
  /// no artwork — which the header treats as "stay on the app surface".
  Color? _accent;

  @override
  void initState() {
    super.initState();
    // rows show which track is loaded, so they follow the player
    _player.addListener(_onPlayerChanged);
    _loadAccent();
  }

  Future<void> _loadAccent() async {
    final colour = await AlbumColor.fromAsset(widget.album.coverUrl);
    if (!mounted || colour == null) return;
    setState(() => _accent = colour);
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayerChanged);
    super.dispose();
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  void _play(Song song) => _player.play(song, queue: _tracks);

  String get _totalLength {
    final seconds = _tracks.fold<int>(0, (sum, s) => sum + s.durationSeconds);
    final minutes = (seconds / 60).round();
    if (minutes < 60) return '$minutes min';
    return '${minutes ~/ 60} hr ${minutes % 60} min';
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, controller) {
        final tinted = _accent != null;

        return Column(
          children: [
            // The tint owns the whole top of the sheet — handle included, and
            // clipped to the sheet's own corner radius — rather than sitting as
            // a band under an untinted strip.
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                color: _accent ?? kNeuSurface,
                width: double.infinity,
                child: Column(
                  children: [
                    // grab handle, so the sheet reads as draggable
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: tinted ? Colors.white54 : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),

                    _header(),
                  ],
                ),
              ),
            ),

            Divider(height: 1, color: Colors.grey.shade200),

            Expanded(
              child: ListView.builder(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: _tracks.length,
                itemBuilder: (context, index) => _row(_tracks[index], index),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _header() {
    final album = widget.album;
    final tinted = _accent != null;
    // on a tinted header the app's greys disappear, so everything goes white
    final titleColour = tinted ? Colors.white : Colors.black87;
    final subColour = tinted ? Colors.white70 : Colors.grey.shade600;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            // A single soft drop shadow, not neuCard: the neumorphic pair
            // includes a WHITE highlight top-left, which only works on the
            // app's grey surface. Over a sampled album colour it reads as a
            // pale smear, so the cover gets an ordinary shadow instead — the
            // same call the config file makes for floating panels.
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(width: 104, height: 104, child: _cover(album)),
            ),
          ),
          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ALBUM',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: subColour,
                  ),
                ),
                const SizedBox(height: 2),
                // the one line that is worth reading in full, so it runs
                // rather than clipping
                MarqueeText(
                  album.title,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: titleColour,
                  ),
                ),
                if (album.artist != null)
                  Text(
                    album.artist!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: GoogleFonts.poppins(fontSize: 13, color: subColour),
                  ),

                const SizedBox(height: 10),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (_tracks.isNotEmpty) _play(_tracks.first);
                      },
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          // brand blue disappears against a blue cover, so on
                          // a tinted header the button inverts instead
                          color: tinted
                              ? Colors.white
                              : const Color(0xFF00003C),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: tinted ? Colors.black87 : Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        '${_tracks.length} songs · $_totalLength',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: subColour,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Song song, int index) {
    final isCurrent = _player.isCurrent(song);
    final failed = _player.failedId == song.id;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _play(song),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            // the number gives way to a play glyph on the loaded track, the
            // same swap the web's rows make
            SizedBox(
              width: 24,
              child: Center(
                child: isCurrent
                    ? Icon(
                        _player.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 18,
                        color: const Color(0xFF00003C),
                      )
                    : Text(
                        '${index + 1}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isCurrent
                          ? const Color(0xFF00003C)
                          : Colors.black87,
                    ),
                  ),
                  if (failed)
                    Text(
                      'No audio file yet',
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
                      softWrap: false,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 8),
            Text(
              formatDuration(song.durationSeconds),
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Colors.grey.shade400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cover(Album album) {
    final url = album.coverUrl;
    if (url == null || url.isEmpty) return _gradientCover(album);

    return Image.asset(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _gradientCover(album),
    );
  }

  /// Reuses the song artwork's gradient so an album with no cover looks like
  /// its tracks do.
  Widget _gradientCover(Album album) => TrackArtwork(
    song: Song(
      id: album.id,
      title: album.title,
      durationSeconds: 0,
      coverUrl: null,
    ),
    size: 104,
    radius: 18,
  );
}
