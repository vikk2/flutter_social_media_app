import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Secondary text — the author and artist lines under a title.
///
/// Shared because the greys these replaced were chosen against a pure white
/// page and fell under 3:1 once the app moved onto the tinted kNeuSurface.
const Color kTextMuted = Color(0xFF616161); // grey 700

/// Least important text — dates, durations, counts. Lighter than [kTextMuted],
/// but still holds ~4:1 on kNeuSurface.
const Color kTextFaint = Color(0xFF757575); // grey 600

/// Heading above a section or rail — "Course for you", "Best Albums", and so on.
///
/// Shared so the rails read the same on every screen; they had drifted to three
/// different sizes and colours.
///
/// [fontSize] is only for screens whose headings sit tighter to their content
/// than the rails this was sized for; leave it alone elsewhere so the pages
/// don't drift apart again.
TextStyle sectionHeading({double fontSize = 20}) => GoogleFonts.poppins(
  fontSize: fontSize,
  fontWeight: FontWeight.w600,
  color: Colors.black87,
);
