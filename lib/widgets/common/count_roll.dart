import 'package:flutter/material.dart';

class CountRoll extends StatefulWidget {
  final int value;
  final TextStyle? style;

  const CountRoll({required this.value, this.style, super.key});

  @override
  State<CountRoll> createState() => _CountRollState();
}

class _CountRollState extends State<CountRoll> {
  /// Which way the last change went. Kept as state rather than derived, because
  /// the animation runs *after* the value has already changed.
  bool _rising = true;

  @override
  void didUpdateWidget(CountRoll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _rising = widget.value > oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Someone who has asked the OS to reduce motion gets the new number
    // outright — AnimatedSwitcher would otherwise still slide it.
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300);

    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        // Both digits are laid out in the same spot, and the box is sized by
        // the number arriving — otherwise 9 → 10 would jump wide and settle.
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey<int>(widget.value);
          // Rising: the new one enters from below, the old one leaves upward.
          // Falling is the same two moves in reverse. The outgoing child's
          // animation runs backwards, so one tween covers both.
          final begin = incoming
              ? (_rising ? const Offset(0, 1) : const Offset(0, -1))
              : (_rising ? const Offset(0, -1) : const Offset(0, 1));

          return SlideTransition(
            position: Tween<Offset>(
              begin: begin,
              end: Offset.zero,
            ).animate(animation),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: Text(
          '${widget.value}',
          key: ValueKey<int>(widget.value),
          style: widget.style,
        ),
      ),
    );
  }
}
