import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:kaifinn_mobile/config/api_config.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';

/// Where a share went. Only [profile] puts the post on your own profile; the
/// rest are a record that the post left the app, and nothing more.
class ShareChannel {
  static const profile = 'profile';
  static const copyLink = 'copy_link';
  static const native = 'native';
}

/// What the API says after a share or an unshare.
class ShareOutcome {
  final int shareCount;

  /// Whether the post now sits on your profile's Shares tab.
  final bool sharedToProfile;

  const ShareOutcome({required this.shareCount, required this.sharedToProfile});

  factory ShareOutcome.fromJson(Map<String, dynamic> json) {
    return ShareOutcome(
      shareCount: json['share_count'] ?? 0,
      sharedToProfile: json['shared_to_profile'] ?? false,
    );
  }
}

/// Who put a post on their profile, and when.
///
/// A post carries no trace of this on its own — it's the *share* that has an
/// owner and a timestamp, which is why the Shares tab and the detail header
/// need this alongside the post rather than inside it.
class SharedBy {
  final int shareId;

  /// Carried alongside so undoing a share doesn't need the post passed with it.
  final int postId;

  final int userId;
  final String username;
  final String? avatarUrl;
  final DateTime sharedAt;

  const SharedBy({
    required this.shareId,
    required this.postId,
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.sharedAt,
  });
}

/// One row of the Shares tab: the post, plus who shared it.
class SharedPost {
  final Post post;
  final SharedBy sharedBy;

  const SharedPost({required this.post, required this.sharedBy});
}

/// Which posts you've put on your profile, as last seen this session.
///
/// The same problem [FollowStore] solves: a post can be on screen in the feed,
/// its detail, and the Shares tab at once, and sharing from any of them has to
/// move all three. This is the one place that answer lives.
///
/// Screens write on toggle and rebuild on [version].
class ShareStore {
  /// Bumped on every write. Listen to rebuild.
  static final ValueNotifier<int> version = ValueNotifier(0);

  static final Map<int, bool> _shared = {};

  /// What we last knew about [postId], or null if this session never asked.
  static bool? get(int postId) => _shared[postId];

  static void set(int postId, bool shared) {
    if (_shared[postId] == shared) return; // no write, no rebuild
    _shared[postId] = shared;
    version.value++;
  }

  /// Dropped on logout, so the next account doesn't inherit these.
  static void clear() {
    if (_shared.isEmpty) return;
    _shared.clear();
    version.value++;
  }
}

/// Sharing a post — to your own profile, to the clipboard, or out to the OS.
///
/// The share text lives here rather than at the call sites so a post reads the
/// same wherever it was shared from.
class ShareService {
  /// Puts [post] on your profile's Shares tab. Sharing something already there
  /// is a no-op on the API, so a double tap can't duplicate it.
  static Future<ShareOutcome> shareToProfile(int postId) {
    return recordShare(postId, channel: ShareChannel.profile);
  }

  /// Takes it back off your profile. The underlying post is untouched.
  static Future<ShareOutcome> unshareFromProfile(int postId) async {
    final token = await AuthService().getToken();

    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId/share'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return ShareOutcome.fromJson(data['data']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to unshare post');
    }
  }

  /// The posts [userId] has shared to their profile, newest first.
  static Future<List<SharedPost>> getProfileShares(int userId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/shares'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, 'Failed to load shares');
    }

    final rows = (data['data']['posts'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    return rows.map(sharedPostFrom).toList();
  }

  /// The API flattens the post's own fields alongside the share's, so the post
  /// parses out of the same map and the share wraps it.
  static SharedPost sharedPostFrom(Map<String, dynamic> json) {
    return SharedPost(
      post: Post.fromJson(json),
      sharedBy: SharedBy(
        shareId: json['share_id'] ?? 0,
        postId: json['id'] ?? 0,
        userId: json['shared_by_id'] ?? 0,
        username: json['shared_by_username'] ?? '',
        avatarUrl: json['shared_by_avatar_url'],
        sharedAt: Post.parseLocalWallClock(json['shared_at']),
      ),
    );
  }

  /// Copies the post's link, and records that it happened.
  ///
  /// Returns the new tally so the caller can move the count, the same way
  /// [shareToSystem] and the profile toggle do — a copy counts as a share, and
  /// the card should say so without waiting for a refetch. Null when only the
  /// logging failed; the link is on the clipboard either way.
  static Future<ShareOutcome?> copyLink(int postId) async {
    await Clipboard.setData(ClipboardData(text: postUrl(postId)));
    // Best effort: the link is already on the clipboard, which is what the user
    // asked for. A failed log isn't worth an error in front of them.
    try {
      return await recordShare(postId, channel: ShareChannel.copyLink);
    } catch (_) {
      return null;
    }
  }

  /// Opens the OS share sheet, and records the share if the user went through
  /// with it.
  ///
  /// [context] must be the *tapped widget's* — on iPad the sheet is a popover
  /// and needs the button's position to point at, or it throws.
  static Future<int?> shareToSystem(BuildContext context, Post post) async {
    final result = await SharePlus.instance.share(
      ShareParams(
        text: _shareText(post),
        subject: 'Post by ${post.authorUsername}',
        sharePositionOrigin: _originFrom(context),
      ),
    );

    // 'dismissed' means the sheet was opened and closed again — nothing was
    // shared, so nothing is recorded. 'unavailable' is the platform saying it
    // can't tell; treating that as a share would inflate the count on every
    // cancelled sheet, so it doesn't count either.
    if (result.status != ShareResultStatus.success) return null;

    try {
      final outcome = await recordShare(post.id);
      post.shareCount = outcome.shareCount;
      return outcome.shareCount;
    } catch (_) {
      return null;
    }
  }

  /// What actually gets sent. The body is trimmed — a preview that runs on for
  /// paragraphs just gets cut off by the receiving app anyway.
  static String _shareText(Post post) {
    final body = post.content.trim();
    final excerpt = body.length > 120 ? '${body.substring(0, 120)}…' : body;

    // An image-only post has nothing to quote, so it goes out as just the link.
    if (excerpt.isEmpty) return postUrl(post.id);
    return '$excerpt\n\n— ${post.authorUsername} on Kaifinn\n${postUrl(post.id)}';
  }

  static String postUrl(int postId) => '${ApiConfig.webBaseUrl}/posts/$postId';

  /// The tapped widget's rectangle in screen space, which iPad anchors its
  /// popover to. Null on the platforms that ignore it.
  static Rect? _originFrom(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Logs a share against the post and returns the new total.
  static Future<ShareOutcome> recordShare(
    int postId, {
    String channel = ShareChannel.native,
  }) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId/share'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'channel': channel}),
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return ShareOutcome.fromJson(data['data']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to record share');
    }
  }
}
