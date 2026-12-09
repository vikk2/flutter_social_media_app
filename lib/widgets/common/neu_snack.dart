import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/spacing.dart';

const Color _kBrandBlue = Color(0xFF00003C);
const Color _kDanger = Color(0xFFE53935);
const Color _kSuccess = Color(0xFF2E7D32);

/// What happened, which decides the icon and its colour. The card itself stays
/// the surface colour either way — a red or green panel would shout across the
/// whole screen for something that is only worth a glance.
enum NeuSnackTone { success, error, info }

OverlayEntry? _current;
Timer? _timer;

/// A confirmation that rises out of the surface just above the bottom nav.
///
/// An overlay rather than a [SnackBar]: a floating snackbar is positioned by
/// whichever [Scaffold] happens to catch it, and the feed's inner Scaffold
/// knows nothing about the nav bar that HomeScreen paints over it — so the
/// margin needed to clear the nav pushed the card up into the posts instead.
/// Here the offset is stated once and nothing else gets a say.
void showNeuSnack(
  BuildContext context,
  String message, {
  NeuSnackTone tone = NeuSnackTone.success,
  Duration duration = const Duration(milliseconds: 2600),

  /// Whether to leave room for HomeScreen's bottom nav. True on the tabs it
  /// paints over; false on a pushed screen that has no nav under it, where the
  /// gap would otherwise leave the card hovering in the middle of nothing.
  bool aboveNav = true,
}) {
  // rootOverlay so the card clears any nested navigator — a bottom sheet's
  // route would otherwise draw over the top of it.
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  // One at a time: two stacking would sit on top of each other, and the second
  // is always the one worth reading.
  _dismiss();

  final entry = OverlayEntry(
    builder: (_) =>
        _NeuSnackHost(message: message, tone: tone, aboveNav: aboveNav),
  );
  _current = entry;
  overlay.insert(entry);

  _timer = Timer(duration, _dismiss);
}

void _dismiss() {
  _timer?.cancel();
  _timer = null;
  _current?.remove();
  _current = null;
}

class _NeuSnackHost extends StatefulWidget {
  final String message;
  final NeuSnackTone tone;
  final bool aboveNav;

  const _NeuSnackHost({
    required this.message,
    required this.tone,
    required this.aboveNav,
  });

  @override
  State<_NeuSnackHost> createState() => _NeuSnackHostState();
}

class _NeuSnackHostState extends State<_NeuSnackHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    return Positioned(
      left: 16,
      right: 16,
      // Clears the home indicator, then sits 16 above it — plus the nav bar
      // where there is one. HomeScreen paints that nav over the body, so this
      // is the only thing keeping the card off it.
      bottom:
          (widget.aboveNav ? kBottomNavHeight + 8 : 8) +
          MediaQuery.viewPaddingOf(context).bottom +
          8,
      child: FadeTransition(
        opacity: curve,
        // Rises a little as it fades in, so it reads as coming up from behind
        // the nav rather than appearing on top of the screen.
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.4),
            end: Offset.zero,
          ).animate(curve),
          child: Material(
            color: Colors.transparent,
            child: _NeuSnackCard(message: widget.message, tone: widget.tone),
          ),
        ),
      ),
    );
  }
}

class _NeuSnackCard extends StatelessWidget {
  final String message;
  final NeuSnackTone tone;

  const _NeuSnackCard({required this.message, required this.tone});

  @override
  Widget build(BuildContext context) {
    // Three colours that can be told apart at a glance and without reading:
    // green went well, red did not, blue is neither. Grey used to stand for
    // info, which against a grey card said nothing at all.
    final (icon, color) = switch (tone) {
      NeuSnackTone.success => (
        HugeIcons.strokeRoundedCheckmarkCircle02,
        _kSuccess,
      ),
      NeuSnackTone.error => (HugeIcons.strokeRoundedAlert02, _kDanger),
      NeuSnackTone.info => (
        HugeIcons.strokeRoundedInformationCircle,
        _kBrandBlue,
      ),
    };

    return Container(
      decoration: BoxDecoration(
        color: kNeuSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          ...neuExtruded(distance: 4, blur: 12),
          // One extra, darker than the surface pair: this card floats over the
          // feed's white posts as often as over kNeuSurface, and the soft
          // neumorphic shadow alone disappears against white.
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      // The accent runs to the card's edge, so the corners have to be the
      // clip and not just the fill.
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          children: [
            // A stripe of the tone's colour down the leading edge, floor to
            // ceiling. This is what makes the card readable across a room:
            // success or failure lands before a word of it has been read, and
            // a neumorphic panel on its own is by design almost the same
            // colour as everything around it.
            Container(width: 5, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The glyph sits in a well tinted with its own colour — the
                    // second place the tone is stated, and the one the eye lands
                    // on after the stripe.
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        boxShadow: neuExtruded(distance: 2, blur: 5),
                      ),
                      child: HugeIcon(
                        icon: icon,
                        size: 19,
                        color: color,
                        strokeWidth: 2.2,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        message,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
