import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart'
    show neuMessageDialog;
import 'package:kaifinn_mobile/services/course_services.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';

const Color _kBrandBlue = Color(0xFF00003C);

const Color _kBrandLight = Color(0xFF26264F);
const Color _kBrandDark = Color(0xFF00002A);

class EnrollSwipe extends StatefulWidget {
  final int courseId;

  final bool enrolled;

  final double price;

  final void Function(bool enrolled, int enrollmentCount) onChanged;

  final Color surface;

  const EnrollSwipe({
    required this.courseId,
    required this.enrolled,
    required this.price,
    required this.onChanged,
    this.surface = kNeuWell,
    super.key,
  });

  @override
  State<EnrollSwipe> createState() => _EnrollSwipeState();
}

class _EnrollSwipeState extends State<EnrollSwipe> {
  static const double _height = 56;
  static const double _knob = 46;
  static const double _pad = 5;

  double _drag = 0;
  bool _dragging = false;
  bool _busy = false;

  /// How far along the track the knob is, 0 to 1. Read by the label, which
  /// talks back as you go.
  double _progress = 0;

  double _travel(double width) => (width - _knob - _pad * 2).clamp(0, 4000);

  double _restOffset(double width) => widget.enrolled ? _travel(width) : 0;

  String get _priceLabel =>
      widget.price == 0 ? 'Free' : '\$${widget.price.toStringAsFixed(2)}';

  /// Changes as you drag: an instruction to start with, encouragement in the
  /// middle, and a small celebration at the end.
  String get _labelText {
    if (widget.enrolled) return "You're in! 🎉";
    if (_busy) return 'Signing you up…';
    if (_progress > 0.75) return 'Almost yours!';
    if (_progress > 0.35) return 'Keep going…';
    if (_progress > 0.05) return 'Nice, keep sliding';
    return widget.price == 0
        ? 'Slide to join · Free'
        : 'Slide to join · $_priceLabel';
  }

  Future<void> _commit() async {
    if (_busy) return;

    // No second gate: the swipe past halfway is the deliberate act, and asking
    // again only invites a change of mind.
    setState(() => _busy = true);

    try {
      final result = await CoursesService().toggleEnroll(widget.courseId);
      if (!mounted) return;
      widget.onChanged(result.enrolled, result.enrollmentCount);

      if (result.enrolled) {
        await neuMessageDialog(
          context,
          icon: HugeIcons.strokeRoundedCheckmarkBadge02,
          title: 'Purchase successful',
          animation: 'assets/animations/success_check.json',
          message: 'Added to My courses.',
          buttonLabel: 'Start learning',
        );
      }
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(
        context,
        'Failed to update enrollment',
        tone: NeuSnackTone.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _dragging = false;
        });
      }
    }
  }

  Widget _label({required bool muted}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 60),
        child: Text(
          _labelText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: muted
                ? (widget.enrolled ? _kBrandBlue : kTextMuted)
                : Colors.white,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final travel = _travel(width);
        final rest = _restOffset(width);
        final offset = _dragging ? _drag : rest;
        final progress = travel == 0 ? 0.0 : offset / travel;
        _progress = progress;
        final locked = widget.enrolled || _busy;

        return Opacity(
          opacity: _busy ? 0.6 : 1,
          child: SizedBox(
            height: _height,
            child: Stack(
              children: [
                // The track is a groove: the knob is the one thing standing
                // proud of it, which is what says "this is the part you move".
                NeuInset(
                  radius: _height / 2,
                  depth: 7,
                  padding: EdgeInsets.zero,
                  well: widget.surface,
                  child: SizedBox(width: width, height: _height),
                ),

                // The base copy, on the part the blue has not reached.
                _label(muted: true),

                // Swept in solid behind the knob.
                Positioned(
                  left: _pad,
                  top: _pad,
                  bottom: _pad,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: _dragging ? 0 : 180),
                    curve: Curves.easeOut,
                    width: _knob + offset,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_kBrandLight, _kBrandDark],
                      ),
                      borderRadius: BorderRadius.circular(_height / 2),
                    ),
                  ),
                ),

                // The same words again in white, clipped to exactly what the
                // blue covers — so a letter is half muted and half white as the
                // edge crosses it, rather than the line switching all at once.
                ClipRect(
                  clipper: _SweepClipper(_pad + _knob + offset, _height),
                  child: _label(muted: false),
                ),

                AnimatedPositioned(
                  duration: Duration(milliseconds: _dragging ? 0 : 180),
                  curve: Curves.easeOut,
                  left: _pad + offset,
                  top: _pad,
                  child: GestureDetector(
                    onHorizontalDragStart: locked
                        ? null
                        : (_) => setState(() {
                            _dragging = true;
                            _drag = rest;
                          }),
                    onHorizontalDragUpdate: locked
                        ? null
                        : (details) => setState(() {
                            _drag = (_drag + details.delta.dx).clamp(
                              0.0,
                              travel,
                            );
                          }),
                    onHorizontalDragEnd: locked
                        ? null
                        : (_) {
                            // Past the halfway mark the gesture counts; short
                            // of it the knob springs back where it started.
                            final crossed = progress > 0.5;
                            setState(() => _dragging = false);
                            if (crossed) _commit();
                          },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      curve: Curves.easeOut,
                      width: _knob,
                      height: _knob,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        // Lit across the face from the top-left when it rests,
                        // the other way round while held — the tilt is what
                        // makes it read as moulded rather than filled.
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _dragging || _busy
                              ? const [_kBrandDark, _kBrandLight]
                              : const [_kBrandLight, _kBrandDark],
                        ),
                        // Held, it sits down in the groove and casts almost
                        // nothing; released, it stands proud of the track.
                        boxShadow: _dragging || _busy
                            ? const [
                                BoxShadow(
                                  color: kNeuShadowDeep,
                                  offset: Offset(1, 1),
                                  blurRadius: 3,
                                ),
                              ]
                            : neuExtruded(distance: 3, blur: 7),
                      ),
                      child: Center(
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : HugeIcon(
                                icon: widget.enrolled
                                    ? HugeIcons.strokeRoundedTick02
                                    : HugeIcons.strokeRoundedArrowRight01,
                                size: 20,
                                color: Colors.white,
                                strokeWidth: 2.2,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Clips the white label to whatever the blue sweep covers.
class _SweepClipper extends CustomClipper<Rect> {
  final double width;
  final double height;

  const _SweepClipper(this.width, this.height);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, height);

  @override
  bool shouldReclip(_SweepClipper old) => old.width != width;
}
