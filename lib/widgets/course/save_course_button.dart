import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart'
    show neuMessageDialog;
import 'package:kaifinn_mobile/services/course_services.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// The bookmark the web app draws, so the two say "saved" with one shape.
/// Painted black and tinted through a [ColorFilter]: `none` stays unpainted,
/// which is what keeps the hollow state hollow.
const String _kBookmarkOutline =
    '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17 3a2 2 0 0 1 2 2v15a1 1 0 0 1-1.496.868l-4.512-2.578a2 2 0 0 0-1.984 0l-4.512 2.578A1 1 0 0 1 5 20V5a2 2 0 0 1 2-2z"/></svg>';

const String _kBookmarkFilled =
    '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="#000000" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17 3a2 2 0 0 1 2 2v15a1 1 0 0 1-1.496.868l-4.512-2.578a2 2 0 0 0-1.984 0l-4.512 2.578A1 1 0 0 1 5 20V5a2 2 0 0 1 2-2z"/></svg>';

enum SaveCourseVariant { icon, pill }

class SaveCourseButton extends StatefulWidget {
  final int courseId;

  final bool initialSaved;

  final SaveCourseVariant variant;

  const SaveCourseButton({
    required this.courseId,
    required this.initialSaved,
    this.variant = SaveCourseVariant.icon,
    super.key,
  });

  @override
  State<SaveCourseButton> createState() => _SaveCourseButtonState();
}

class _SaveCourseButtonState extends State<SaveCourseButton> {
  static const double _size = 38;

  late bool _saved =
      SavedCourseStore.get(widget.courseId) ?? widget.initialSaved;
  bool _busy = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    SavedCourseStore.version.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    SavedCourseStore.version.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    final stored = SavedCourseStore.get(widget.courseId);
    if (!mounted || stored == null || stored == _saved) return;
    setState(() => _saved = stored);
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final previous = _saved;

    setState(() {
      _saved = !previous;
      _busy = true;
    });
    SavedCourseStore.set(widget.courseId, !previous);

    try {
      final saved = await CoursesService().toggleSave(widget.courseId);
      if (!mounted) return;
      setState(() => _saved = saved);
      SavedCourseStore.set(widget.courseId, saved);

      // Only on a save: taking something away needs no congratulating.
      if (saved) {
        await neuMessageDialog(
          context,
          icon: HugeIcons.strokeRoundedCheckmarkBadge02,
          title: 'Saved for later',
          animation: 'assets/animations/success_check.json',
          message: 'Added to Saved for later.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saved = previous);
      SavedCourseStore.set(widget.courseId, previous);
      showNeuSnack(context, 'Failed to save course', tone: NeuSnackTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final icon = SvgPicture.string(
      _saved ? _kBookmarkFilled : _kBookmarkOutline,
      width: 18,
      height: 18,
      colorFilter: ColorFilter.mode(
        _saved ? _kBrandBlue : kTextMuted,
        BlendMode.srcIn,
      ),
    );

    final Widget content = widget.variant == SaveCourseVariant.pill
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 8),
              Text(
                _saved ? 'Saved' : 'Save for later',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _saved ? _kBrandBlue : kTextMuted,
                ),
              ),
            ],
          )
        : icon;

    final EdgeInsets padding = widget.variant == SaveCourseVariant.pill
        ? const EdgeInsets.symmetric(horizontal: 16, vertical: 11)
        : EdgeInsets.zero;

    final BoxConstraints constraints = widget.variant == SaveCourseVariant.pill
        ? const BoxConstraints(minHeight: _size)
        : const BoxConstraints.tightFor(width: _size, height: _size);

    final double radius = _size / 2;

    // Saved is a key held down: carved into the surface until you press it
    // again, when it pops back out.
    final Widget face = _saved
        ? NeuInset(
            radius: radius,
            depth: 6,
            padding: padding,
            child: ConstrainedBox(
              constraints: constraints,
              child: Center(widthFactor: 1, child: content),
            ),
          )
        : Container(
            constraints: constraints,
            padding: padding,
            decoration: BoxDecoration(
              color: kNeuSurface,
              borderRadius: BorderRadius.circular(radius),
              // Untouched, the relief is barely there: a full neu shadow reads
              // as a ring drawn around the button over a card's artwork rather
              // than as light falling on it.
              boxShadow: _pressed
                  ? null
                  : [
                      BoxShadow(
                        color: kNeuShadow.withValues(alpha: 0.5),
                        offset: const Offset(2, 2),
                        blurRadius: 5,
                      ),
                      BoxShadow(
                        color: kNeuLight.withValues(alpha: 0.85),
                        offset: const Offset(-2, -2),
                        blurRadius: 5,
                      ),
                    ],
            ),
            child: Center(widthFactor: 1, child: content),
          );

    return GestureDetector(
      onTap: _toggle,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: Opacity(
        opacity: _busy ? 0.6 : 1,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          offset: Offset(0, _pressed && !_saved ? 0.04 : 0),
          child: face,
        ),
      ),
    );
  }
}
