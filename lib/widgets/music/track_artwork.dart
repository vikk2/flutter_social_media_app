import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/music.dart';

/// A song's cover, with the deterministic gradient tile behind it for the
/// tracks whose artwork is missing.
///
/// Shared by the mini bar and the now-playing screen so the same song looks
/// the same in both. The gradient is keyed off the id, so it never changes
/// between screens or rebuilds.
const List<List<Color>> _coverGradients = [
  [Color(0xFF8B5CF6), Color(0xFF4F46E5)],
  [Color(0xFFFB7185), Color(0xFFDB2777)],
  [Color(0xFFFBBF24), Color(0xFFEA580C)],
  [Color(0xFF34D399), Color(0xFF0D9488)],
  [Color(0xFF38BDF8), Color(0xFF2563EB)],
  [Color(0xFFD946EF), Color(0xFF9333EA)],
];

class TrackArtwork extends StatelessWidget {
  const TrackArtwork({
    super.key,
    required this.song,
    this.size = 48,
    this.radius = 12,
  });

  final Song song;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = song.coverUrl;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url != null && url.isNotEmpty
            ? Image.asset(url, fit: BoxFit.cover, errorBuilder: _fallback)
            : _gradient(),
      ),
    );
  }

  Widget _fallback(BuildContext _, Object _, StackTrace? _) => _gradient();

  Widget _gradient() {
    final colors = _coverGradients[song.id % _coverGradients.length];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedMusicNote01,
          color: Colors.white.withValues(alpha: 0.9),
          size: size * 0.4,
          strokeWidth: 1.6,
        ),
      ),
    );
  }
}
