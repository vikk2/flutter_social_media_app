import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/widgets/post/media_author_strip.dart';
import 'package:video_player/video_player.dart';

/// Full-screen playback for a single clip, with no run of media around it.
///
/// Controls are hand-drawn rather than borrowed from a package: the app has one
/// player, and chewie would pull in a second design language for it.
class VideoPlayerScreen extends StatelessWidget {
  const VideoPlayerScreen({
    super.key,
    required this.url,
    this.authorUserId,
    this.authorUsername,
    this.authorAvatarUrl,
    this.caption,
  });

  final String url;

  /// Who posted it and what they said. Optional, so the player still works for
  /// a clip opened from somewhere that has no post behind it.
  final int? authorUserId;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: VideoPlayerView(
        url: url,
        authorUserId: authorUserId,
        authorUsername: authorUsername,
        authorAvatarUrl: authorAvatarUrl,
        caption: caption,
        onClose: () => Navigator.pop(context),
      ),
    );
  }
}

/// The player itself, without a screen around it.
///
/// Split out so the media viewer can put one on each page of a swipeable run
/// of attachments: a post's images and clips are one set, and stepping between
/// them shouldn't depend on which kind you happened to open first.
class VideoPlayerView extends StatefulWidget {
  const VideoPlayerView({
    super.key,
    required this.url,
    required this.onClose,
    this.authorUserId,
    this.authorUsername,
    this.authorAvatarUrl,
    this.caption,
    this.active = true,
  });

  final String url;

  /// What the close button does. A screen pops itself; a page in a viewer pops
  /// the viewer.
  final VoidCallback onClose;

  final int? authorUserId;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final String? caption;

  /// Whether this is the page being looked at. A clip swiped away from stops
  /// rather than playing on out of sight — two soundtracks at once is the
  /// thing a viewer of mixed media most obviously gets wrong.
  final bool active;

  @override
  State<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<VideoPlayerView>
    with SingleTickerProviderStateMixin {
  late final VideoPlayerController _controller;
  bool _ready = false;
  bool _failed = false;
  bool _muted = false;

  /// Chrome hides itself while the clip runs so nothing sits over it, and stays
  /// put whenever it is paused — there is nothing to get out of the way of, and
  /// a paused player with no controls looks broken.
  bool _showChrome = true;
  Timer? _idleTimer;

  /// True while a finger is on the scrubber. The knob only exists then: at
  /// rest the bar is a progress line, not a control asking to be dragged.
  bool _scrubbing = false;

  /// Where the finger is along the bar, 0..1, while dragging. The bubble
  /// follows this rather than the player's position, which lags a seek.
  double _scrubAt = 0;

  /// A second, silent decoder used only to draw the frame under the finger.
  ///
  /// The main controller cannot do this job: showing a frame means seeking to
  /// it, and seeking the player is exactly what has not been committed to yet.
  /// Built on first drag, kept for the life of the screen, and never played.
  VideoPlayerController? _preview;
  bool _previewReady = false;
  DateTime _lastPreviewSeek = DateTime.fromMillisecondsSinceEpoch(0);

  /// Seeks are throttled: a drag fires many times a second and each seek is a
  /// decode. 80ms is under the eye's threshold for "it follows my finger".
  static const Duration _previewThrottle = Duration(milliseconds: 80);

  /// A long caption is two lines until asked. Expanding it also stops the
  /// chrome timing out — reading takes longer than three seconds.
  bool _captionExpanded = false;

  static const Duration _idle = Duration(seconds: 3);
  static const Duration _skip = Duration(seconds: 10);

  /// How far along the bar is drawn, 0..1.
  ///
  /// Its own notifier rather than a field read during build: it changes every
  /// frame while the clip runs, and only the track needs to be repainted for
  /// it — rebuilding the whole player sixty times a second to move a line
  /// would be paid for in dropped frames elsewhere.
  final ValueNotifier<double> _progress = ValueNotifier(0);

  /// The last position the player actually reported, and when it arrived.
  ///
  /// video_player reports a few times a second, not every frame, so a bar
  /// driven straight off it advances in visible steps. These two are what the
  /// ticker projects from between reports.
  Duration _reportedPosition = Duration.zero;
  Duration _reportedAt = Duration.zero;

  /// Runs only while there is a moving line on screen to keep up with.
  late final Ticker _ticker = createTicker(_onFrame);
  Duration _now = Duration.zero;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..addListener(_onPlayerTick)
      ..initialize()
          .then((_) {
            if (!mounted) return;
            setState(() => _ready = true);
            // A page built alongside the visible one is loaded but not
            // started — PageView keeps a neighbour alive either side.
            if (widget.active) {
              _controller.play();
              _armIdleTimer();
            }
          })
          .catchError((_) {
            if (!mounted) return;
            setState(() => _failed = true);
          });
  }

  Future<void> _ensurePreview() async {
    if (_preview != null) return;

    final preview = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _preview = preview;
    try {
      await preview.initialize();
      await preview.setVolume(0);
      if (!mounted) return;
      setState(() => _previewReady = true);
    } catch (_) {
      // no preview frame; the bubble falls back to the time alone
    }
  }

  void _seekPreview(Duration to) {
    final now = DateTime.now();
    if (now.difference(_lastPreviewSeek) < _previewThrottle) return;
    _lastPreviewSeek = now;
    _preview?.seekTo(to);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _progress.dispose();
    _idleTimer?.cancel();
    _preview?.dispose();
    _controller.removeListener(_onPlayerTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(VideoPlayerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;

    if (widget.active) {
      if (_ready) {
        _controller.play();
        setState(() => _showChrome = true);
        _armIdleTimer();
      }
    } else {
      _controller.pause();
      _idleTimer?.cancel();
      _syncTicker();
      // Back to the top, so coming back to it starts the clip rather than
      // resuming a few seconds in from wherever the swipe caught it.
      _controller.seekTo(Duration.zero);
    }
  }

  // the position and the play/pause glyph both live on this value
  void _onPlayerTick() {
    if (!mounted) return;

    final position = _controller.value.position;
    if (position != _reportedPosition) {
      _reportedPosition = position;
      _reportedAt = _now;
      _publishProgress();
    }

    _syncTicker();
    setState(() {});
  }

  /// Whether the bar is both moving and being looked at. A paused clip's line
  /// stays where it is, and a hidden one is not worth a frame callback.
  bool get _needsTicker =>
      _ready && _showChrome && !_scrubbing && _controller.value.isPlaying;

  void _syncTicker() {
    if (_needsTicker) {
      if (_ticker.isActive) return;
      // A Ticker's elapsed time restarts at zero, so the baseline it is
      // projected from has to restart with it — otherwise the first frames
      // after a resume measure "since" against a clock that no longer exists.
      _now = Duration.zero;
      _reportedPosition = _controller.value.position;
      _reportedAt = Duration.zero;
      _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onFrame(Duration elapsed) {
    _now = elapsed;
    _publishProgress();
  }

  /// The reported position plus however long ago it was reported — which is
  /// where the picture on screen actually is, and what makes the line move at
  /// the speed of the clip rather than in jumps.
  void _publishProgress() {
    final value = _controller.value;
    final total = value.duration.inMilliseconds;
    if (total <= 0) {
      _progress.value = 0;
      return;
    }

    var position = _reportedPosition;
    if (value.isPlaying && !_scrubbing) {
      final since = _now - _reportedAt;
      if (since > Duration.zero) {
        position += since * value.playbackSpeed;
      }
    }

    _progress.value = (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  void _armIdleTimer() {
    _idleTimer?.cancel();
    if (!_controller.value.isPlaying || _captionExpanded || _scrubbing) return;
    _idleTimer = Timer(_idle, () {
      if (!mounted) return;
      setState(() => _showChrome = false);
      _syncTicker();
    });
  }

  void _toggleChrome() {
    setState(() => _showChrome = !_showChrome);
    if (_showChrome) _armIdleTimer();
    _syncTicker();
  }

  void _togglePlay() {
    _controller.value.isPlaying ? _controller.pause() : _controller.play();
    setState(() => _showChrome = true);
    _armIdleTimer();
  }

  void _skipBy(Duration delta) {
    final target = _controller.value.position + delta;
    final duration = _controller.value.duration;
    _controller.seekTo(
      target < Duration.zero
          ? Duration.zero
          : (target > duration ? duration : target),
    );
    _armIdleTimer();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _controller.setVolume(_muted ? 0 : 1);
    _armIdleTimer();
  }

  String _clock(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    // an hour-long clip is rare, so the hour slot only appears when it is real
    if (hours > 0)
      return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.value;

    return GestureDetector(
      // opaque, or this defers to its children: only the video itself would
      // answer a tap, and the black either side of a portrait clip is most
      // of the screen
      behavior: HitTestBehavior.opaque,
      onTap: _toggleChrome,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(child: _stage()),

          // Scrims, not a solid bar: the controls need contrast, the clip
          // needs to stay visible under them.
          AnimatedOpacity(
            opacity: _showChrome ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: !_showChrome,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black54, Colors.transparent],
                        stops: [0, 0.28],
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Colors.black87, Colors.transparent],
                        stops: [0, 0.32],
                      ),
                    ),
                  ),
                  _topBar(),
                  if (_ready) _transport(),
                  if (_ready) _bottomBar(value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stage() {
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'This video could not be played',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
        ),
      );
    }
    if (!_ready) {
      return const CircularProgressIndicator(color: Colors.white);
    }
    return AspectRatio(
      aspectRatio: _controller.value.aspectRatio,
      child: VideoPlayer(_controller),
    );
  }

  Widget _topBar() {
    return Positioned(
      top: MediaQuery.viewPaddingOf(context).top + 4,
      left: 4,
      right: 4,
      child: Row(
        children: [
          _roundButton(Icons.close, onTap: widget.onClose, size: 24),
          const Spacer(),
          if (_ready)
            _roundButton(
              _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              onTap: _toggleMute,
              size: 22,
            ),
        ],
      ),
    );
  }

  /// Skip / play / skip, centred. The middle button is the one people aim for,
  /// so it is bigger and the other two sit at arm's length either side.
  Widget _transport() {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _roundButton(
            Icons.replay_10_rounded,
            onTap: () => _skipBy(-_skip),
            size: 28,
          ),
          const SizedBox(width: 28),
          GestureDetector(
            onTap: _togglePlay,
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _controller.value.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
          ),
          const SizedBox(width: 28),
          _roundButton(
            Icons.forward_10_rounded,
            onTap: () => _skipBy(_skip),
            size: 28,
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(VideoPlayerValue value) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewPaddingOf(context).bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MediaAuthorStrip(
              authorUserId: widget.authorUserId,
              authorUsername: widget.authorUsername,
              authorAvatarUrl: widget.authorAvatarUrl,
              caption: widget.caption,
              // An open caption keeps the controls up: reading takes longer
              // than the three seconds they give themselves.
              onExpanded: (expanded) {
                _captionExpanded = expanded;
                _armIdleTimer();
              },
              // the clip would otherwise keep playing, and talking, behind the
              // profile
              onOpenAuthor: _controller.pause,
            ),

            _scrubPreview(value),

            // Slider rather than VideoProgressIndicator: it comes with a thumb
            // and a hit area a finger can actually land on.
            SliderTheme(
              data: SliderThemeData(
                trackHeight: _scrubbing ? 5 : 2.5,
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
                overlayColor: Colors.white24,
                trackShape: const RectangularSliderTrackShape(),
                // The knob is drawn at zero radius until a finger is down. The
                // slider still takes the drag either way — the hit area comes
                // from the widget, not from the thumb being visible.
                thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: _scrubbing ? 7 : 0,
                  elevation: 0,
                  pressedElevation: 0,
                ),
                overlayShape: _scrubbing
                    ? const RoundSliderOverlayShape(overlayRadius: 16)
                    : SliderComponentShape.noOverlay,
              ),
              // Only the track is rebuilt as the line advances — everything
              // above it is still on the player's own two-a-second updates.
              child: ValueListenableBuilder<double>(
                valueListenable: _progress,
                builder: (context, progress, _) => Slider(
                  // While dragging, the bar follows the FINGER, not the
                  // player: the player is deliberately held still until the
                  // finger lifts, so reading its position here would leave the
                  // fill behind while the bubble moved.
                  value: _scrubbing ? _scrubAt : progress,
                  onChangeStart: (v) {
                    _idleTimer?.cancel();
                    _ensurePreview();
                    setState(() {
                      _scrubbing = true;
                      _scrubAt = v;
                    });
                    _syncTicker();
                  },
                  onChanged: (v) {
                    setState(() => _scrubAt = v);
                    _seekPreview(value.duration * v);
                  },
                  onChangeEnd: (v) {
                    // the player only moves once the finger lifts; until then
                    // the bubble was the whole preview
                    _controller.seekTo(value.duration * v);
                    // Where the finger left it, so the line does not snap back
                    // to the old position while the seek lands.
                    _reportedPosition = value.duration * v;
                    _reportedAt = _now;
                    _progress.value = v;
                    setState(() => _scrubbing = false);
                    _syncTicker();
                    _armIdleTimer();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The time you are dragging to, in a chip that follows the finger.
  ///
  /// There is no filmstrip here: video_player cannot decode a frame off the
  /// timeline without moving the playhead, and the playhead is already moving
  /// — the full-screen picture updates as you drag, so it IS the preview. This
  /// only answers "where exactly", which the picture cannot.
  Widget _scrubPreview(VideoPlayerValue value) {
    const chipWidth = 132.0;
    final preview = _preview;
    final ratio = preview?.value.aspectRatio ?? 16 / 9;
    final frameHeight = chipWidth / (ratio <= 0 ? 16 / 9 : ratio);

    return AnimatedSize(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      alignment: Alignment.bottomCenter,
      child: !_scrubbing
          ? const SizedBox(width: double.infinity)
          : LayoutBuilder(
              builder: (context, constraints) {
                // the chip must not hang off either end of the track
                final left = (constraints.maxWidth * _scrubAt - chipWidth / 2)
                    .clamp(0.0, constraints.maxWidth - chipWidth);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    height: frameHeight + 26,
                    child: Stack(
                      children: [
                        Positioned(
                          left: left,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: chipWidth,
                                  height: frameHeight,
                                  child: ColoredBox(
                                    color: Colors.black,
                                    child: _previewReady && preview != null
                                        ? VideoPlayer(preview)
                                        : const Center(
                                            child: SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white24,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _clock(value.duration * _scrubAt),
                                style: _timeStyle,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  /// Who posted it, above the scrubber. Rides with the rest of the chrome, so
  /// it clears the screen while the clip plays and comes back on a tap.
  // guards the divide: duration is zero until metadata lands, and Slider
  // rejects anything outside 0..1
  TextStyle get _timeStyle => GoogleFonts.poppins(
    color: Colors.white,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  Widget _roundButton(
    IconData icon, {
    required VoidCallback onTap,
    double size = 24,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: size),
      ),
    );
  }
}
