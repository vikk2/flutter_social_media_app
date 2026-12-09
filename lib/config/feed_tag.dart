import 'package:flutter/foundation.dart';

/// The hashtag the feed is filtered by, or null for everything.
///
/// A ValueNotifier held statically, like FollowStore: a tag can be tapped from
/// a card in the feed, from the post detail screen, or from a profile, and all
/// of them have to reach the same feed without threading a callback through
/// every screen between.
class FeedTagStore {
  static final ValueNotifier<String?> tag = ValueNotifier<String?>(null);

  static void set(String? value) => tag.value = value;
  static void clear() => tag.value = null;

  /// Whether [content] carries this tag. Case-insensitive, and anchored on the
  /// '#' so "#art" does not match "#article".
  static bool matches(String content, String tag) {
    final pattern = RegExp(
      '#${RegExp.escape(tag)}(?![\\p{L}\\p{M}\\p{N}_])',
      unicode: true,
      caseSensitive: false,
    );
    return pattern.hasMatch(content);
  }
}
