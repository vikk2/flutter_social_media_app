import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/user.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';

/// The follow counts on a profile, plus whether the signed-in user follows it.
///
/// One request covers the whole header: the API answers all three together so
/// the button and the counts never disagree.
class FollowStats {
  final int followerCount;
  final int followingCount;

  /// Whether *you* follow this profile. Always false on your own.
  final bool isFollowing;

  /// Whether this profile follows *you* — what turns "Follow" into "Follow
  /// back". Their decision, not yours, so nothing here ever flips it
  /// optimistically; it changes only on a refetch.
  final bool followsYou;

  const FollowStats({
    required this.followerCount,
    required this.followingCount,
    required this.isFollowing,
    this.followsYou = false,
  });

  factory FollowStats.fromJSON(Map<String, dynamic> json) {
    return FollowStats(
      followerCount: json['follower_count'] ?? 0,
      followingCount: json['following_count'] ?? 0,
      isFollowing: json['is_following'] ?? false,
      followsYou: json['follows_you'] ?? false,
    );
  }

  /// The counts as they read after following or unfollowing this profile.
  /// Saves a refetch: only this profile's follower tally moves, and by one.
  FollowStats withFollowing(bool following) {
    return FollowStats(
      followerCount: followerCount + (following ? 1 : -1),
      followingCount: followingCount,
      isFollowing: following,
      // untouched: following someone doesn't change whether they follow you
      followsYou: followsYou,
    );
  }
}

/// Who you follow, as last seen by any screen in this session.
///
/// A [Post] carries `isFollowingAuthor`, but there is one of those per post —
/// following an author from their profile, or from one of their cards, leaves
/// every other card by them stale until the next fetch. This is the one place
/// that answer lives, so all of them move together.
///
/// Screens write on toggle and rebuild on [version], the same shape as
/// [UserAvatar]'s cache.
class FollowStore {
  /// Bumped on every write. Listen to rebuild.
  static final ValueNotifier<int> version = ValueNotifier(0);

  static final Map<int, bool> _following = {};

  /// What we last knew about [userId], or null if this session never asked.
  /// Null means "no opinion" — fall back to whatever the payload said.
  static bool? get(int userId) => _following[userId];

  static void set(int userId, bool following) {
    if (_following[userId] == following) return; // no write, no rebuild
    _following[userId] = following;
    version.value++;
  }

  /// Dropped on logout, so the next account doesn't inherit these.
  static void clear() {
    if (_following.isEmpty) return;
    _following.clear();
    version.value++;
  }
}

class FollowService {
  /// Follows the user if you don't already, unfollows if you do. Returns the
  /// state it left you in.
  Future<bool> toggleFollow(int userId) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/follow'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return data['data']['following'] ?? false;
    } else {
      throw ApiClient.errorFrom(data, 'Failed to follow');
    }
  }

  Future<FollowStats> getStats(int userId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/follow-stats'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return FollowStats.fromJSON(data['data']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load follow stats');
    }
  }

  /// The people following [userId], newest first. The API caps the list.
  Future<List<User>> getFollowers(int userId) {
    return _userList('/users/$userId/followers', 'followers');
  }

  /// The people [userId] follows, newest first.
  Future<List<User>> getFollowing(int userId) {
    return _userList('/users/$userId/following', 'following');
  }

  /// Both list endpoints answer the same shape under different keys.
  Future<List<User>> _userList(String path, String key) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final users = data['data'][key] as List? ?? [];
      return users.map((json) => User.fromJSON(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load $key');
    }
  }
}
