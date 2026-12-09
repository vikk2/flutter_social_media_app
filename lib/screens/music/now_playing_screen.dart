import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/album_color.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/services/music_player.dart';
import 'package:kaifinn_mobile/services/music_service.dart' show formatDuration;
import 'package:kaifinn_mobile/widgets/music/track_artwork.dart';

/// The full player: big artwork, seek, transport, volume — the mobile shape of
/// the web's player dropdown.
class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  Color? _accent;

  @override
  void initState() {
    super.initState();
    // Already sampled while the track was starting, in almost every case — so
    // the screen opens on the colour instead of animating into it.
    final cover = MusicPlayer.instance.current?.coverUrl;
    _accent = AlbumColor.cached(cover);
    _sampledFor = _accent != null ? cover : null;
  }

  bool get _tinted => _accent != null;

  /// On the album's colour everything goes white; on the app surface it keeps
  /// the ordinary ink. One pair, so a control can never be half-converted.
  Color get _ink => _tinted ? Colors.white : Colors.black87;
  Color get _inkSoft => _tinted ? Colors.white70 : Colors.grey.shade600;
  Color get _trackIdle => _tinted ? Colors.white24 : kNeuShadow;

  /// Which cover [_accent] was read from, so a track change re-samples and the
  /// same track does not.
  String? _sampledFor;

  /// Samples the current cover if it is not the one already showing. Called
  /// from build, so it defers the work rather than setting state mid-frame.
  void _syncAccent(String? coverUrl) {
    if (coverUrl == _sampledFor) return;
    _sampledFor = coverUrl;

    if (coverUrl == null || coverUrl.isEmpty) {
      if (_accent != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _accent = null);
        });
      }
      return;
    }

    AlbumColor.fromAsset(coverUrl).then((colour) {
      // a fast skip can land after this one was asked for
      if (!mounted || coverUrl != _sampledFor) return;
      setState(() => _accent = colour);
    });
  }

  @override
  Widget build(BuildContext context) {
    final player = MusicPlayer.instance;
    final tinted = _tinted;

    return _page(player, tinted);
  }

  Widget _page(MusicPlayer player, bool tinted) {
    return Scaffold(
      backgroundColor: _accent ?? kNeuSurface,
      // the colour runs under the status bar and the app bar, so the screen
      // reads as one surface rather than a tinted panel with a grey lid
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        // the clock and the battery are drawn by the OS, and they are dark by
        // default — on a dark album colour they disappear along with the arrow
        systemOverlayStyle: tinted
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        // white on the album's colour, ordinary ink on the grey surface — the
        // same pair every other control on this screen uses
        leading: IconButton(
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            color: _ink,
            strokeWidth: 1.8,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Now playing',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: tinted ? Colors.white : Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      // The whole screen wears the album's colour. Everything on it is white,
      // which the sampler guarantees is legible: it caps luminance at 0.58 for
      // exactly this reason.
      body: ListenableBuilder(
        listenable: player,
        builder: (context, _) {
          final song = player.current;
          _syncAccent(song?.coverUrl);
          if (song == null) {
            return Center(
              child: Text(
                'Nothing is playing',
                style: GoogleFonts.poppins(color: _inkSoft),
              ),
            );
          }

          final failed = player.failedId == song.id;
          final width = MediaQuery.sizeOf(context).width;
          final art = (width - 96).clamp(180.0, 320.0);

          return SingleChildScrollView(
            // The body starts at y=0 now that it runs behind the app bar, so
            // the space the bar and the status bar occupy has to be given
            // back here — without this the artwork sits under both.
            padding: EdgeInsets.fromLTRB(
              24,
              MediaQuery.paddingOf(context).top + kToolbarHeight + 8,
              24,
              32,
            ),
            child: Column(
              children: [
                // A plain drop shadow, not neuCard: the neumorphic pair
                // includes a white highlight that only works on the app's
                // grey surface, and this now sits on the album's own colour.
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: TrackArtwork(song: song, size: art, radius: 28),
                ),
                const SizedBox(height: 28),

                Text(
                  song.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  failed ? 'No audio file yet' : (song.artist ?? ''),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    // a red that survives being laid on any album colour
                    color: failed
                        ? (_tinted
                              ? const Color(0xFFFFB4AE)
                              : const Color(0xFFE53935))
                        : _inkSoft,
                  ),
                ),
                if (song.album != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    song.album!,
                    style: GoogleFonts.poppins(fontSize: 12, color: _inkSoft),
                  ),
                ],

                const SizedBox(height: 24),
                _seek(player),
                const SizedBox(height: 8),
                _transport(player),
                const SizedBox(height: 20),
                _volume(player),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _seek(MusicPlayer player) {
    final total = player.duration.inMilliseconds;
    final value = total <= 0
        ? 0.0
        : (player.position.inMilliseconds / total).clamp(0.0, 1.0);

    return Column(
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 3,
            activeTrackColor: _ink,
            inactiveTrackColor: _trackIdle,
            thumbColor: _ink,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: value,
            // a track with no duration yet cannot be scrubbed to anywhere
            onChanged: total <= 0
                ? null
                : (v) =>
                      player.seek(Duration(milliseconds: (total * v).round())),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(player.position.inSeconds),
                style: _timeStyle,
              ),
              Text(
                formatDuration(player.duration.inSeconds),
                style: _timeStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _transport(MusicPlayer player) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _round(Icons.skip_previous_rounded, player.previous, size: 30),
        const SizedBox(width: 24),
        GestureDetector(
          onTap: player.toggle,
          child: Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: Color(0xFF00003C),
              shape: BoxShape.circle,
            ),
            child: Icon(
              player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
        ),
        const SizedBox(width: 24),
        _round(Icons.skip_next_rounded, player.next, size: 30),
      ],
    );
  }

  Widget _volume(MusicPlayer player) {
    return Row(
      children: [
        HugeIcon(
          icon: HugeIcons.strokeRoundedVolumeLow,
          size: 18,
          color: _inkSoft,
          strokeWidth: 1.8,
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              activeTrackColor: _inkSoft,
              inactiveTrackColor: _trackIdle,
              thumbColor: _inkSoft,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(value: player.volume, onChanged: player.setVolume),
          ),
        ),
        HugeIcon(
          icon: HugeIcons.strokeRoundedVolumeHigh,
          size: 18,
          color: _inkSoft,
          strokeWidth: 1.8,
        ),
      ],
    );
  }

  Widget _round(IconData icon, VoidCallback onTap, {double size = 20}) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: size, color: _ink),
    );
  }

  TextStyle get _timeStyle => GoogleFonts.poppins(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: _inkSoft,
  );
}
