import 'package:flutter/material.dart';

/// The same fallback the web app uses (see web/app/utils/avatar.ts): show
/// default-avatar.png whenever there is no avatar_url, and swap to it if the
/// remote image fails to load.
const AssetImage kDefaultAvatar = AssetImage(
  'assets/images/default-avatar.png',
);

/// Null when there is nothing to load, so callers can fall back to the default.
ImageProvider? avatarImage(String? url) {
  if (url == null || url.isEmpty) return null;
  return NetworkImage(url);
}

/// Circular avatar with the web's fallback behaviour.
///
/// The remote image is the *foreground* and the default is the *background*,
/// so a failed load reveals the default underneath instead of an empty circle.
///
/// Pass [borderRadius] (with [width]/[height]) for the rounded-rectangle form
/// the story rail uses; everything else gets the default circle.
class AvatarImage extends StatelessWidget {
  final String? url;
  final double radius;
  final BorderRadius? borderRadius;
  final double? width;
  final double? height;

  const AvatarImage({
    required this.url,
    this.radius = 18,
    this.borderRadius,
    this.width,
    this.height,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final provider = avatarImage(url);

    if (borderRadius == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white,
        backgroundImage: kDefaultAvatar,
        foregroundImage: provider,
        onForegroundImageError: provider == null ? null : (error, stack) {},
      );
    }

    // Same layering as the circle: the default sits underneath, so a remote
    // image that fails to load just uncovers it.
    return ClipRRect(
      borderRadius: borderRadius!,
      child: SizedBox(
        width: width ?? radius * 2,
        height: height ?? radius * 2,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Image(image: kDefaultAvatar, fit: BoxFit.cover),
            if (provider != null)
              Image(
                image: provider,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}
