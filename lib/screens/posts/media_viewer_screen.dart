import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/media.dart';
import 'package:kaifinn_mobile/screens/posts/video_player_screen.dart';
import 'package:kaifinn_mobile/widgets/post/media_author_strip.dart';

const List<Shadow> _controlShadow = [
  Shadow(color: Colors.black54, blurRadius: 6),
];

/// Full screen for a post's attachments, swipeable end to end.
///
/// One viewer for both kinds. A post carries its images and clips as one
/// ordered set, and until now opening a photo let you swipe the photos while
/// opening a clip was a dead end — so the fourth attachment was reachable or
/// not depending on which of the first three you happened to tap. Here the run
/// is the post's own, in the post's own order.
class MediaViewerScreen extends StatefulWidget {
  /// Every attachment on the post, images and clips together, in the order the
  /// post carries them.
  final List<String> urls;

  final int initialIndex;

  /// Who posted it and what they said, for the clip pages — a video fills the
  /// screen, so the player is the only place that context can go.
  final int? authorUserId;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final String? caption;

  const MediaViewerScreen({
    required this.urls,
    this.initialIndex = 0,
    this.authorUserId,
    this.authorUsername,
    this.authorAvatarUrl,
    this.caption,
    super.key,
  });

  @override
  State<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends State<MediaViewerScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  bool _showChrome = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isVideo(int index) => isVideoUrl(widget.urls[index]);

  bool get _hasAuthorStrip => MediaAuthorStrip.hasContent(
    username: widget.authorUsername,
    caption: widget.caption,
  );

  @override
  Widget build(BuildContext context) {
    // A clip brings its own controls, its own scrim and its own close button,
    // so the viewer's chrome would be a second set on top of the first.
    final showChrome = _showChrome && !_isVideo(_index);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.urls.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, index) =>
                _isVideo(index) ? _videoPage(index) : _photoPage(index),
          ),
          // A caption over a pale photo needs its own ground, the way the
          // player's controls do.
          if (!_isVideo(_index) && _hasAuthorStrip)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: showChrome ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const SizedBox(
                    height: 200,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Colors.black87, Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Who posted it and what they said, the same block the player
          // carries — an attachment should not lose its author for being a
          // photograph. Only over photos: a clip draws its own, above its
          // controls, where the two belong together.
          if (!_isVideo(_index))
            Positioned(
              left: 20,
              right: 20,
              bottom: MediaQuery.viewPaddingOf(context).bottom + 18,
              child: IgnorePointer(
                ignoring: !showChrome,
                child: AnimatedOpacity(
                  opacity: showChrome ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: MediaAuthorStrip(
                    // Keyed to the page, so opening one photo's caption does
                    // not leave the next one's already open.
                    key: ValueKey(widget.urls[_index]),
                    authorUserId: widget.authorUserId,
                    authorUsername: widget.authorUsername,
                    authorAvatarUrl: widget.authorAvatarUrl,
                    caption: widget.caption,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              // Faded out, the close button must not still swallow taps.
              ignoring: !showChrome,
              child: AnimatedOpacity(
                opacity: showChrome ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                // A pale photo reaches the top of the screen, so the controls
                // get a scrim of their own rather than relying on the black
                // background.
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.55),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white,
                            shadows: _controlShadow,
                          ),
                          tooltip: 'Close',
                        ),
                        const Spacer(),
                        // Only worth showing when there is more than one to
                        // move between.
                        if (widget.urls.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: Text(
                              '${_index + 1} / ${widget.urls.length}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                                shadows: _controlShadow,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _photoPage(int index) {
    return GestureDetector(
      onTap: () => setState(() => _showChrome = !_showChrome),
      child: InteractiveViewer(
        // Zoomed in, the drag pans the image; PageView only takes the gesture
        // back once it is scaled out again.
        minScale: 1,
        maxScale: 4,
        child: Center(
          child: Image.network(
            widget.urls[index],
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
            errorBuilder: (context, error, stack) => const Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 48,
            ),
          ),
        ),
      ),
    );
  }

  /// The same player the clip used to open on its own, one page in.
  ///
  /// Keyed by url so PageView cannot hand one clip's controller to another
  /// page when the list shifts under it.
  Widget _videoPage(int index) {
    return VideoPlayerView(
      key: ValueKey(widget.urls[index]),
      url: widget.urls[index],
      // Only the page being looked at plays; the neighbours PageView keeps
      // alive stay silent.
      active: index == _index,
      onClose: () => Navigator.pop(context),
      authorUserId: widget.authorUserId,
      authorUsername: widget.authorUsername,
      authorAvatarUrl: widget.authorAvatarUrl,
      caption: widget.caption,
    );
  }
}
