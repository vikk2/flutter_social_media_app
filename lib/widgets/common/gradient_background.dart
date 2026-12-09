import 'package:flutter/material.dart';

/// A reusable full-screen background that fades from blue at the top
/// to white at the bottom.
///
/// Wrap a [Scaffold] with this and set the Scaffold's (and any AppBar's)
/// `backgroundColor` to [Colors.transparent] so the gradient shows through.
class GradientBackground extends StatelessWidget {
  final Widget child;

  const GradientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.1, 0.4],
          colors: [
            Color(0xFF00003C), // blue top
            Colors.white, // white bottom
          ],
        ),
      ),
      child: child,
    );
  }
}
