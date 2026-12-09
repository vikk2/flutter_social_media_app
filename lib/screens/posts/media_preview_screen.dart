import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';

/// A look at what you picked, before it is posted.
///
/// Local files, not URLs: this runs in the composer, where nothing has been
/// uploaded yet — which is why it cannot reuse MediaViewerScreen or
/// VideoPlayerScreen, both of which fetch over the network.
///
/// Swipes between everything attached, so checking a set is one gesture rather
/// than closing and reopening each tile.
class MediaPreviewScreen extends StatefulWidget {
  const MediaPreviewScreen({
    super.key,
    required this.files,
    required this.isVideo,
    this.initialIndex = 0,
  });

  final List<File> files;

  /// Parallel to [files] — the composer already knows which is which from the
  /// picker, so nothing here has to guess from a file extension.
  final List<bool> isVideo;
  final int initialIndex;

  @override
  State<MediaPreviewScreen> createState() => _MediaPreviewScreenState();
}

class _MediaPreviewScreenState extends State<MediaPreviewScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.files.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, index) => widget.isVideo[index]
                ? _LocalVideo(file: widget.files[index])
                : InteractiveViewer(
                    // pinch to check the detail of a photo before it goes out
                    minScale: 1,
                    maxScale: 4,
                    child: Center(child: Image.file(widget.files[index])),
                  ),
          ),

          Positioned(
            top: MediaQuery.viewPaddingOf(context).top + 8,
            left: 8,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          if (widget.files.length > 1)
            Positioned(
              bottom: MediaQuery.viewPaddingOf(context).bottom + 20,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  '${_index + 1} / ${widget.files.length}',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A picked clip, played from disk. Tap to start and stop — this is a check,
/// not the player, so it carries no transport of its own.
class _LocalVideo extends StatefulWidget {
  const _LocalVideo({required this.file});

  final File file;

  @override
  State<_LocalVideo> createState() => _LocalVideoState();
}

class _LocalVideoState extends State<_LocalVideo> {
  late final VideoPlayerController _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file)
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _ready = true);
        _controller.play();
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _controller.value.isPlaying ? _controller.pause() : _controller.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    return GestureDetector(
      onTap: _toggle,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: _controller.value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
            if (!_controller.value.isPlaying)
              Icon(
                Icons.play_arrow_rounded,
                size: 64,
                color: Colors.white.withValues(alpha: 0.9),
                shadows: const [Shadow(color: Colors.black54, blurRadius: 12)],
              ),
          ],
        ),
      ),
    );
  }
}
