import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The colour an album "is", read from its artwork.
///
/// A hand-rolled port of dominantColor() in the web's AlbumModal.vue rather
/// than palette_generator: the two clients should tint the same record the same
/// way, and that means the same scoring, not merely a similar one.
///
/// The method, in order:
///   1. decode the cover at 32x32 — the decoder's own downscale averages
///      neighbouring pixels, which is both fast and a free denoise
///   2. throw away transparent, near-black and near-white pixels: every cover
///      has fields of those and they say nothing about the record
///   3. bucket what is left by 4 bits per channel, so near-identical shades
///      count as one colour
///   4. score each bucket count * (1 + saturation * 2). THIS IS THE POINT: the
///      most COMMON colour on a cover is usually a muted background, but the
///      colour an album reads as is the vivid one, so a saturated bucket wins
///      on a third of the area
///   5. cap the winner's luminance so white text stays legible, scaling all
///      three channels together to keep the hue
class AlbumColor {
  /// Covers do not change, so a sampled colour is worth keeping for the
  /// session — reopening the same album should not decode it again.
  static final Map<String, Color?> _cache = {};

  /// Above this and white text starts to fail. Matches the web's 0.58, which
  /// is where that cap was left after being raised twice.
  static const double _maxLuminance = 0.58;

  /// What has already been sampled, without waiting. Null means "not read
  /// yet" — a screen can paint the colour on its very first frame instead of
  /// opening grey and fading, which is what makes navigation look laggy.
  static Color? cached(String? assetPath) {
    if (assetPath == null || assetPath.isEmpty) return null;
    return _cache[assetPath];
  }

  static Future<Color?> fromAsset(String? assetPath) async {
    if (assetPath == null || assetPath.isEmpty) return null;
    if (_cache.containsKey(assetPath)) return _cache[assetPath];

    Color? colour;
    try {
      colour = await _sample(assetPath);
    } catch (_) {
      // a missing or unreadable asset just leaves the header untinted
      colour = null;
    }

    _cache[assetPath] = colour;
    return colour;
  }

  static Future<Color?> _sample(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: 32,
      targetHeight: 32,
    );
    final frame = await codec.getNextFrame();
    final bytes = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    if (bytes == null) return null;

    final pixels = bytes.buffer.asUint8List();
    final buckets = <int, _Bucket>{};

    for (var i = 0; i + 3 < pixels.length; i += 4) {
      final r = pixels[i], g = pixels[i + 1], b = pixels[i + 2];
      if (pixels[i + 3] < 125) continue;

      final max = [r, g, b].reduce((a, b) => a > b ? a : b);
      final min = [r, g, b].reduce((a, b) => a < b ? a : b);
      if (max < 20 || min > 240) continue;

      final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
      (buckets[key] ??= _Bucket()).add(r, g, b);
    }
    if (buckets.isEmpty) return null;

    _Bucket? best;
    var bestScore = -1.0;
    for (final bucket in buckets.values) {
      final score = bucket.score;
      if (score > bestScore) {
        bestScore = score;
        best = bucket;
      }
    }
    if (best == null) return null;

    var r = best.r / best.n, g = best.g / best.n, b = best.b / best.n;
    final luminance = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
    if (luminance > _maxLuminance) {
      final k = _maxLuminance / luminance;
      r *= k;
      g *= k;
      b *= k;
    }

    return Color.fromARGB(255, r.round(), g.round(), b.round());
  }
}

class _Bucket {
  int n = 0;
  int r = 0;
  int g = 0;
  int b = 0;

  void add(int red, int green, int blue) {
    n++;
    r += red;
    g += green;
    b += blue;
  }

  double get score {
    final avgR = r / n, avgG = g / n, avgB = b / n;
    final max = [avgR, avgG, avgB].reduce((a, b) => a > b ? a : b);
    final min = [avgR, avgG, avgB].reduce((a, b) => a < b ? a : b);
    final saturation = max == 0 ? 0.0 : (max - min) / max;
    return n * (1 + saturation * 2);
  }
}
