import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';

/// The like heart: one outline asset, painted solid once [filled].
///
/// Shared by the feed card and the post detail's action bar so a post's like
/// button looks the same wherever it is tapped.
class HeartIcon extends StatelessWidget {
  static const String _asset = 'assets/icons/heart-outline.svg';

  /// Patched variants, cached by what was asked for — every card that wants
  /// the same heart reuses one string rather than re-reading the asset.
  static final Map<String, Future<String>> _variants = {};

  static Future<String> _load({
    required bool filled,
    required double? strokeWidth,
  }) {
    final key = '$filled-$strokeWidth';
    return _variants[key] ??= rootBundle.loadString(_asset).then((svg) {
      var out = svg;
      if (filled) out = out.replaceFirst('fill="none"', 'fill="currentColor"');
      if (strokeWidth != null) {
        // The asset is drawn on a 512 viewBox; the app's icons quote their
        // weight against a 24 one (HugeIcons' strokeWidth: 1.8). Scale, so a
        // heart set to 1.8 looks the same weight as the icons beside it.
        final scaled = strokeWidth * 512 / 24;
        out = out.replaceFirst(
          RegExp(r'stroke-width="[^"]*"'),
          'stroke-width="$scaled"',
        );
      }
      return out;
    });
  }

  static const double defaultSize = 22; // matches the feed card's action icons

  /// The weight every icon in this app is drawn at. A default rather than
  /// something each call site repeats: the heart sits beside HugeIcons in both
  /// places it appears, and it should never be the odd one out.
  static const double defaultStrokeWidth = 1.8;

  final bool filled;
  final Color color;
  final double size;

  /// Line weight, in the same units as the HugeIcons around it. Pass null to
  /// keep the asset's own, much heavier, stroke.
  final double? strokeWidth;

  const HeartIcon({
    required this.filled,
    required this.color,
    this.size = defaultSize,
    this.strokeWidth = defaultStrokeWidth,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final tint = ColorFilter.mode(color, BlendMode.srcIn);

    // nothing to patch: the asset as shipped
    if (!filled && strokeWidth == null) return _outline(tint);

    return FutureBuilder<String>(
      future: _load(filled: filled, strokeWidth: strokeWidth),
      builder: (context, snapshot) {
        final svg = snapshot.data;
        // only ever pending on the very first paint of a variant
        if (svg == null) return _outline(tint);

        return SvgPicture.string(
          svg,
          width: size,
          height: size,
          colorFilter: tint,
        );
      },
    );
  }

  Widget _outline(ColorFilter tint) =>
      SvgPicture.asset(_asset, width: size, height: size, colorFilter: tint);
}
