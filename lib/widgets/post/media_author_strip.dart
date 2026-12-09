import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';

const List<Shadow> _textShadow = [Shadow(color: Colors.black54, blurRadius: 6)];

/// Who posted this and what they said, over the bottom of a full-screen
/// attachment.
///
/// Shared by the video player and the image pages beside it: full screen is
/// full screen, and an attachment shouldn't lose its author for being a
/// photograph. The caption opens and closes in place, so a long post can be
/// read without leaving the picture.
class MediaAuthorStrip extends StatefulWidget {
  final int? authorUserId;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final String? caption;

  /// Told when the caption opens or closes. The video player keeps its chrome
  /// up while a caption is open — reading takes longer than the three seconds
  /// the controls give themselves.
  final ValueChanged<bool>? onExpanded;

  /// Run before leaving for the author's profile — the clip underneath would
  /// otherwise keep playing, and talking, behind it.
  final VoidCallback? onOpenAuthor;

  const MediaAuthorStrip({
    required this.authorUserId,
    required this.authorUsername,
    required this.authorAvatarUrl,
    required this.caption,
    this.onExpanded,
    this.onOpenAuthor,
    super.key,
  });

  /// Whether there is anything at all to draw. Callers ask before reserving
  /// space for it.
  static bool hasContent({String? username, String? caption}) =>
      username != null || (caption?.trim().isNotEmpty ?? false);

  @override
  State<MediaAuthorStrip> createState() => _MediaAuthorStripState();
}

class _MediaAuthorStripState extends State<MediaAuthorStrip> {
  /// A long caption is two lines until asked.
  bool _expanded = false;

  void _toggleCaption() {
    setState(() => _expanded = !_expanded);
    widget.onExpanded?.call(_expanded);
  }

  void _openAuthor() {
    final userId = widget.authorUserId;
    if (userId == null) return;

    widget.onOpenAuthor?.call();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(userId: userId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final username = widget.authorUsername;
    final caption = widget.caption?.trim();
    if (username == null && (caption == null || caption.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (username != null)
            GestureDetector(
              // opaque, or the tap falls through to the chrome toggle behind
              behavior: HitTestBehavior.opaque,
              onTap: _openAuthor,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AvatarImage(url: widget.authorAvatarUrl, radius: 16),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      username,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        shadows: _textShadow,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (caption != null && caption.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleCaption,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // two lines closed: enough to say what the attachment is, not
                  // enough to become the thing on screen. Open, it is capped
                  // and scrolls, so a long post cannot bury the controls.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: _expanded
                          ? MediaQuery.sizeOf(context).height * 0.3
                          : double.infinity,
                    ),
                    child: SingleChildScrollView(
                      physics: _expanded
                          ? const ClampingScrollPhysics()
                          : const NeverScrollableScrollPhysics(),
                      child: Text(
                        caption,
                        maxLines: _expanded ? null : 2,
                        overflow: _expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13,
                          height: 1.35,
                          shadows: _textShadow,
                        ),
                      ),
                    ),
                  ),

                  // Shown whenever the caption could plausibly be clipped —
                  // measuring the real overflow would mean laying the text out
                  // twice for a hint that costs nothing to be wrong about.
                  if (_expanded || caption.length > 70)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _expanded ? 'Show less' : 'Show more',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          shadows: _textShadow,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
