import 'package:flutter/material.dart';

/// The brand colour, and the ramp around it.
///
/// Mirrors `brand` in kaifinn_web/tailwind.config.ts, the same way
/// [kNeuSurface] and its neighbours in neumorphic.dart mirror the surface
/// tokens there — the two apps are meant to look like one product, and a colour
/// that only moves on one side of the wire is how that stops being true.
///
/// This file exists because there was nowhere to put [kBrandSwatch]: the brand
/// had no single home in this app, just `const Color _kBrandBlue =
/// Color(0xFF0037CE)` redeclared privately in thirty-odd screens and widgets.
/// Those are all still there and still carry the value literally. New code
/// should reach for [kBrandPrimary] instead, and the private copies are worth
/// collapsing into it the next time one of those files is open anyway.
const Color kBrandPrimary = Color(0xFF00003C);

/// The ramp, dark to light. Only a handful of these are used today — the chip
/// fill on the profile takes [kBrand50] — but they are what any new tint should
/// be picked from rather than a one-off `withOpacity` on the primary, which
/// muddies against the neumorphic surface instead of sitting on it.
const Color kBrand50 = Color(0xFFEEEEF4);
const Color kBrand100 = Color(0xFFDCDCE8);
const Color kBrand200 = Color(0xFFB9B9CF);
const Color kBrand300 = Color(0xFF8F8FAE);
const Color kBrand400 = Color(0xFF5C5C85);
const Color kBrand500 = Color(0xFF2E2E5C);
const Color kBrand600 = kBrandPrimary;
const Color kBrand700 = Color(0xFF000033);
const Color kBrand800 = Color(0xFF00002A);
const Color kBrand900 = Color(0xFF000020);

/// Material's own defaults — ripple, text selection handles, the text cursor —
/// are derived from the theme's swatch rather than from any colour a screen
/// sets, so the brand has to be expressed as a [MaterialColor] to reach them.
///
/// The shade indices are Material's, not ours: it reads 500 as the resting
/// tone and the neighbours as pressed and hovered states, which is why the ramp
/// above is mapped onto them rather than being renumbered to match the web's
/// scale, where 600 is the primary.
const MaterialColor kBrandSwatch = MaterialColor(0xFF00003C, <int, Color>{
  50: kBrand50,
  100: kBrand100,
  200: kBrand200,
  300: kBrand300,
  400: kBrand400,
  500: kBrandPrimary,
  600: kBrand600,
  700: kBrand700,
  800: kBrand800,
  900: kBrand900,
});
