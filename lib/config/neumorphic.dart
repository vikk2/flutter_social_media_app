import 'package:flutter/material.dart';

/// Neumorphic surface tokens.
///
/// The look depends on the card being the *same* colour as the screen behind
/// it: the shape reads as extruded from the background rather than laid on top
/// of it. That only works on a tinted surface — on pure white the light-side
/// shadow is invisible — so any screen using these must also paint its
/// scaffold [kNeuSurface].
///
/// Currently only the feed's "Coming soon" state opts in — it paints its whole
/// region [kNeuSurface] and extrudes the card from it. Everything else in the
/// app is still flat white.
const Color kNeuSurface = Color(0xFFECF0F3);

/// Highlight (top-left) and shadow (bottom-right) of a single light source.
const Color kNeuLight = Color(0xFFFFFFFF);
const Color kNeuShadow = Color(0xFFD3DBE6);

/// Deeper shade for the *inside* of a groove. [kNeuShadow] is only a few
/// percent off the surface — enough for a soft outer shadow, but it dissolves
/// against the well floor, which is the same colour as the surface.
const Color kNeuShadowDeep = Color(0xFFB0BCCC);

/// Shadows for a surface that sits *above* the background.
List<BoxShadow> neuExtruded({double distance = 5, double blur = 12}) => [
  BoxShadow(
    color: kNeuShadow,
    offset: Offset(distance, distance),
    blurRadius: blur,
  ),
  BoxShadow(
    color: kNeuLight,
    offset: Offset(-distance, -distance),
    blurRadius: blur,
  ),
];

/// Interior of a sunken element. A groove is lit by the same ambient light as
/// everything else, so the floor is the *surface* colour — it's the shading on
/// the walls, not a lighter fill, that makes it read as carved in.
const Color kNeuWell = kNeuSurface;

/// A control pressed *into* the surface: dark shading down the inside of the
/// top-left wall, white down the inside of the bottom-right one. Nothing is
/// drawn outside the shape — the groove ends exactly at its edge.
///
/// [BoxDecoration] has no inset shadow, so the walls are painted — see
/// [_NeuWellPainter]. Shading every wall (rather than a one-sided gradient) is
/// what separates a carved groove from a flat lighter box.
class NeuInset extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// How deep the groove reads. Scales the offset and blur of every wall pass.
  final double depth;

  /// The surface being carved into. Defaults to the app's light [kNeuWell];
  /// pass the screen's own colour on a tinted one, such as the profile
  /// header's blue — the well floor must always match what's behind it.
  final Color? well;

  /// The wall shading, which has to be derived from [well]. On a tinted
  /// surface the default white reads as a rim of paint, not as light.
  final Color? light;
  final Color? shadow;

  const NeuInset({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    this.radius = 24,
    this.depth = 6,
    this.well,
    this.light,
    this.shadow,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);

    // No [BoxShadow] at all: a hollow neither casts shade nor throws light
    // onto the surface around it, and anything bleeding past the edge reads as
    // a box sitting on top. The shape is defined purely by its inside walls.
    return DecoratedBox(
      decoration: BoxDecoration(color: well ?? kNeuWell, borderRadius: shape),
      child: CustomPaint(
        painter: _NeuWellPainter(
          radius: radius,
          depth: depth,
          light: light ?? kNeuLight,
          shadow: shadow ?? kNeuShadowDeep,
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Draws the inside walls of a groove.
///
/// The trick for an inner shadow: clip to the shape, then fill *everything
/// outside* it (an even-odd path) with a blurred paint, nudged so the blur
/// bleeds back over the wall you want shaded.
class _NeuWellPainter extends CustomPainter {
  final double radius;
  final double depth;
  final Color light;
  final Color shadow;

  const _NeuWellPainter({
    required this.radius,
    required this.depth,
    required this.light,
    required this.shadow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );

    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(rrect.outerRect.inflate(depth * 6)),
      Path()..addRRect(rrect),
    );

    canvas.save();
    canvas.clipRRect(rrect);

    void wall(Color color, Offset offset, double blur) {
      canvas.drawPath(
        outside.shift(offset),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }

    // Pushing the outside mass down-right shades the top-left wall, and vice
    // versa — the light source stays at the top-left for the whole app.
    //
    // A near-hard rim right at the edge gives the crease, a short falloff
    // settles it onto the floor. The rim alone looks like a border; the
    // falloff alone dissolves.
    //
    // The dark wall stops there: any wider and the shade smears across the
    // top-left interior instead of hugging the edge. The white wall can run
    // wider — on a light surface that extra spread reads as sheen, not blur.
    wall(shadow, Offset(depth * 0.26, depth * 0.26), depth * 0.12);
    wall(shadow, Offset(depth * 0.55, depth * 0.55), depth * 0.4);

    wall(light, Offset(-depth * 0.26, -depth * 0.26), depth * 0.12);
    wall(light, Offset(-depth * 0.6, -depth * 0.6), depth * 0.5);
    wall(light, Offset(-depth * 1.2, -depth * 1.2), depth * 1.6);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_NeuWellPainter old) =>
      old.radius != radius ||
      old.depth != depth ||
      old.light != light ||
      old.shadow != shadow;
}

/// Extruded card decoration at [radius].
BoxDecoration neuCard({
  double radius = 16,
  Color color = kNeuSurface,
  double distance = 5,
  double blur = 12,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: neuExtruded(distance: distance, blur: blur),
  );
}
