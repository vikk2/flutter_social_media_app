import 'package:flutter/material.dart';

/// Text that scrolls itself, endlessly, when it does not fit — and sits still
/// when it does.
///
/// The loop is seamless because the line is drawn TWICE with a gap between the
/// copies. The scroll runs from 0 to exactly one copy's width plus that gap,
/// then snaps back to 0 — at which point the second copy sits precisely where
/// the first one started, so nothing appears to jump.
///
/// Hand-rolled rather than the `marquee` package: this has to fall back to a
/// plain ellipsis when the text fits and when the platform asks for reduced
/// motion, neither of which that package does.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.velocity = 30,
    this.gap = 48,
  });

  final String text;
  final TextStyle? style;

  /// Logical pixels per second. Slow on purpose — this is for reading, not
  /// for showing off.
  final double velocity;

  /// Blank space between the end of one pass and the start of the next.
  final double gap;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  final ScrollController _scroll = ScrollController();

  /// One full pass: a copy of the text plus the gap after it.
  double _cycle = 0;

  @override
  void dispose() {
    _controller?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ensureAnimation(double cycle) {
    // a re-measure (rotation, a different style) restarts the run at the new
    // length rather than scrolling to a stale one
    if (_controller != null && (cycle - _cycle).abs() < 0.5) return;

    _controller?.dispose();
    _cycle = cycle;

    final controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (cycle / widget.velocity * 1000).round(),
      ),
    );

    // Linear, and no pause at the ends: a constant crawl is what makes the
    // wrap invisible. Easing would betray where the loop restarts.
    controller.addListener(() {
      if (_scroll.hasClients) _scroll.jumpTo(controller.value * _cycle);
    });

    _controller = controller;
    // after this frame: starting a repeat during layout rebuilds mid-build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.repeat();
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? DefaultTextStyle.of(context).style;

    // someone who has asked the system to stop animations should not have a
    // title crawling across their screen
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout();

        // An unbounded parent makes this comparison meaningless, and an
        // infinite distance turns the animation's output into NaN — which
        // surfaces as "Offset argument contained a NaN value" rather than
        // anything pointing here.
        final fits =
            !constraints.maxWidth.isFinite ||
            painter.width <= constraints.maxWidth;

        if (fits || reducedMotion) {
          return Text(
            widget.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
        }

        _ensureAnimation(painter.width + widget.gap);

        // A horizontal viewport gives the text unbounded width WITHOUT asking
        // its parent for infinite space. Physics are off: this scrolls itself,
        // it is not a control.
        return SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            children: [
              Text(widget.text, maxLines: 1, softWrap: false, style: style),
              SizedBox(width: widget.gap),
              // the second copy is what the eye lands on as the first leaves
              Text(widget.text, maxLines: 1, softWrap: false, style: style),
            ],
          ),
        );
      },
    );
  }
}
