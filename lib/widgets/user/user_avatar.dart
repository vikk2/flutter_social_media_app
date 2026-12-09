import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';

class UserAvatar extends StatefulWidget {
  final double radius;
  // Defaults to opening the current user's profile; pass to override.
  final VoidCallback? onTap;
  // Set for the rounded-rectangle form (see AvatarImage); null keeps the circle.
  final BorderRadius? borderRadius;
  final double? width;
  final double? height;

  const UserAvatar({
    this.radius = 22,
    this.onTap,
    this.borderRadius,
    this.width,
    this.height,
    super.key,
  });

  static Future<User>? _cache;

  static final ValueNotifier<int> _version = ValueNotifier(0);

  /// Clear the cache after logout or a profile update, and refresh any
  static void invalidate() {
    _cache = null;
    _version.value++;
  }

  /// The signed-in user, cached across the app. Shared so callers that only
  /// need to know *who* is signed in (is this post mine? is this my profile?)
  /// don't each fire their own /users/me.
  static Future<User> currentUser() {
    final cached = _cache;
    if (cached != null) return cached;

    // A *failed* lookup must not be cached: logging out clears the token while
    // avatars are still on screen, so the refresh they kick off 401s. Keeping
    // that rejected future would make every later call fail too — including
    // the next account's, which is how the profile ended up unable to load
    // after switching users.
    late final Future<User> request;
    request = UserService().getProfile().catchError((Object e) {
      if (identical(_cache, request)) _cache = null;
      throw e;
    });
    _cache = request;
    return request;
  }

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  User? user;

  @override
  void initState() {
    super.initState();
    _load();
    UserAvatar._version.addListener(_onInvalidated);
  }

  @override
  void dispose() {
    UserAvatar._version.removeListener(_onInvalidated);
    super.dispose();
  }

  void _onInvalidated() {
    if (!mounted) return;
    setState(() => user = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await UserAvatar.currentUser();
      if (!mounted) return;
      setState(() => user = result);
    } catch (_) {
      // Keep the default avatar if the profile fails to load.
    }
  }

  // Profile is no longer a bottom-nav destination, so push it as a route. It
  // is rebuilt on every open, which keeps its posts in step with any that were
  // created or deleted from another tab.
  Future<void> _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    );
    if (!mounted) return;
    // The profile screen can edit the avatar; pick up a new one on return.
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap ?? _openProfile,
      child: AvatarImage(
        url: user?.avatarUrl,
        radius: widget.radius,
        borderRadius: widget.borderRadius,
        width: widget.width,
        height: widget.height,
      ),
    );
  }
}
