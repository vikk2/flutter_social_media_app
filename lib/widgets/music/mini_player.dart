import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/screens/music/now_playing_screen.dart';
import 'package:kaifinn_mobile/services/music_player.dart';
import 'package:kaifinn_mobile/widgets/music/track_artwork.dart';

/// The strip that says something is playing, sitting above the bottom nav.
///
/// Lives in the app shell rather than the music screen, so playback survives
/// walking off to the feed — the same reason the web keeps its player in the
/// navbar instead of on the music page.
///
/// Renders nothing at all when there is no track, so it costs no space.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = MusicPlayer.instance;

    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final song = player.current;
        if (song == null) return const SizedBox.shrink();

        final failed = player.failedId == song.id;
        final total = player.duration.inMilliseconds;
        final progress = total <= 0
            ? 0.0
            : (player.position.inMilliseconds / total).clamp(0.0, 1.0);

        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NowPlayingScreen()),
          ),
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            decoration: BoxDecoration(
              color: kNeuSurface,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                  child: Row(
                    children: [
                      TrackArtwork(song: song, size: 40, radius: 6),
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
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              failed
                                  ? 'No audio file yet'
                                  : (song.artist ?? ''),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: failed
                                    ? const Color(0xFFE53935)
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // filled: transport reads as a solid shape, not an
                      // outline, everywhere in the app
                      _iconButton(
                        Icon(
                          player.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 26,
                          color: Colors.black87,
                        ),
                        onTap: player.toggle,
                      ),
                      _iconButton(
                        const Icon(
                          Icons.skip_next_rounded,
                          size: 24,
                          color: Colors.black87,
                        ),
                        onTap: player.next,
                      ),
                      _iconButton(
                        const HugeIcon(
                          icon: HugeIcons.strokeRoundedCancel01,
                          size: 18,
                          color: Colors.black87,
                          strokeWidth: 1.8,
                        ),
                        onTap: player.stop,
                      ),
                    ],
                  ),
                ),

                // a hairline of progress along the bottom edge, the same idea
                // as the web pill's resting state
                SizedBox(
                  height: 2,
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: kNeuShadow,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF00003C)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _iconButton(Widget icon, {required VoidCallback onTap}) {
    return IconButton(
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: EdgeInsets.zero,
      icon: icon,
    );
  }
}
