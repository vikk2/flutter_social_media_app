import 'package:flutter/material.dart';

class ArticleThumbnail extends StatelessWidget {
  final String? url;
  final BoxFit fit;

  const ArticleThumbnail({
    required this.url,
    this.fit = BoxFit.cover,
    super.key,
  });

  static final RegExp _seeded = RegExp(r'^/articles/(article\d+)\.\w+$');

  Widget _placeholder() => ColoredBox(color: Colors.grey.shade100);

  @override
  Widget build(BuildContext context) {
    final path = url;
    if (path == null || path.isEmpty) return _placeholder();

    final match = _seeded.firstMatch(path);
    if (match != null) {
      return Image.asset(
        'assets/images/articles/${match.group(1)}.jpg',
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    }

    return Image.network(
      path,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => _placeholder(),
    );
  }
}
