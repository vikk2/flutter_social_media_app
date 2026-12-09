import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// A clip's first frame, with a play badge over it.
///
/// With [autoplay] the tile plays itself once enough of it is on screen and
/// pauses when it scrolls away — muted and looping, the way a feed does it.
/// Sound belongs to the player screen, which is what a tap opens.
class VideoThumbnail extends StatefulWidget {
  const VideoThumbnail.network(
    this.url, {
    super.key,
    this.badgeSize = 32,
    this.autoplay = false,
  }) : file = null;

  const VideoThumbnail.file(
    this.file, {
    super.key,
    this.badgeSize = 32,
    this.autoplay = false,
  }) : url = null;

  final String? url;
  final File? file;
  final double badgeSize;
  final bool autoplay;

  @override
  State<VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends State<VideoThumbnail> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _playing = false;

  /// How much of the tile has to be on screen before it plays. Over half, so
  /// two clips scrolling past each other never both claim to be "the" one on
  /// screen, and a tile peeking in at the edge stays still.
  static const double _visibleEnough = 0.6;

  @override
  void initState() {
    super.initState();
    // An autoplay tile waits until it is on screen before it builds anything:
    // a decoder per card is how a long feed runs the device out of players,
    // and iOS stops handing them out at around sixteen. Everything else (the
    // composer's own picks) is a handful at most, so it builds straight away.
    if (!widget.autoplay) _createController();
  }

  void _createController() {
    if (_controller != null) return;

    final controller = widget.file != null
        ? VideoPlayerController.file(widget.file!)
        : VideoPlayerController.networkUrl(Uri.parse(widget.url!));
    _controller = controller;

    controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          // muted and looping: a feed that makes noise on its own is a feed
          // people scroll past with the phone face down
          if (widget.autoplay) {
            controller.setVolume(0);
            controller.setLooping(true);
          }
          setState(() => _ready = true);
        })
        .catchError((_) {
          // an unreachable or unsupported file just keeps the dark plate
        });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    if (!widget.autoplay || !mounted) return;

    // off screen entirely: hand the decoder back rather than hold one for
    // every card the list has ever built
    if (info.visibleFraction == 0) {
      if (_controller != null) {
        _controller!.dispose();
        _controller = null;
        setState(() {
          _ready = false;
          _playing = false;
        });
      }
      return;
    }

    _createController();

    final controller = _controller;
    if (controller == null || !_ready) return;

    final shouldPlay = info.visibleFraction >= _visibleEnough;
    if (shouldPlay == _playing) return;

    shouldPlay ? controller.play() : controller.pause();
    setState(() => _playing = shouldPlay);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    final tile = ColoredBox(
      color: Colors.black87,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready && controller != null)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: controller.value.size.width,
                height: controller.value.size.height,
                child: VideoPlayer(controller),
              ),
            ),

          if (!_playing)
            Center(
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white.withValues(alpha: 0.9),
                size: 40,
                shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
              ),
            ),
        ],
      ),
    );

    if (!widget.autoplay) return tile;

    // the key has to be stable per clip, or a rebuilt tile is treated as a new
    // one and its visibility is reported from scratch
    return VisibilityDetector(
      key: Key('video-thumb-${widget.url ?? widget.file?.path}'),
      onVisibilityChanged: _onVisibilityChanged,
      child: tile,
    );
  }
}
