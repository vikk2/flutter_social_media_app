import 'dart:convert';
import 'package:kaifinn_mobile/config/api_config.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import 'package:http/http.dart' as http;

/// One page of a feed, and where the next one starts.
///
/// [nextCursor] is null at the end of the list, which is how a caller knows to
/// stop asking. It is opaque — handed back to the API exactly as received —
/// so what a cursor is made of stays the server's business.
class PostPage {
  final List<Post> posts;
  final String? nextCursor;

  const PostPage({required this.posts, this.nextCursor});

  bool get hasMore => nextCursor != null;
}

class PostsService {
  /// Shared by the three feeds, which differ only in their path: the same
  /// envelope, the same tolerance for a null list, the same cursor.
  Future<PostPage> _page(
    String path,
    int limit,
    String? before,
    String onError,
  ) async {
    final token = await AuthService().getToken();

    final uri = Uri.parse(
      '${ApiConfig.baseUrl}$path',
    ).replace(queryParameters: {'limit': '$limit', 'before': ?before});

    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, onError);
    }

    // tolerate a null list so an empty feed renders as empty, not as an error
    final List<dynamic> postsJSON = data['data']?['posts'] ?? [];
    return PostPage(
      posts: postsJSON.map((json) => Post.fromJson(json)).toList(),
      nextCursor: data['data']?['next_cursor'] as String?,
    );
  }

  /// The main feed, newest first. Omit [before] for the first page, then pass
  /// the cursor the previous page came back with.
  Future<PostPage> getFeed({int limit = 20, String? before}) =>
      _page('/posts/', limit, before, 'Failed to load feed');

  /// The "Following" tab: posts by the people you follow, newest first. Your
  /// own posts are not here — nobody follows themselves, and the main feed is
  /// where those show up.
  Future<PostPage> getFollowingFeed({int limit = 20, String? before}) => _page(
    '/posts/following',
    limit,
    before,
    'Failed to load your following feed',
  );

  /// Everything one person has posted, newest first.
  ///
  /// The profile used to fetch the whole feed and filter it down to this
  /// author, which was only ever right because the feed returned every post.
  Future<PostPage> getUserPosts(int userId, {int limit = 20, String? before}) =>
      _page('/posts/user/$userId', limit, before, 'Failed to load posts');

  /// One post, by id. Used where something knows only the id — a notification,
  /// a shared link — and needs the whole post to open the detail screen.
  Future<Post> getPostById(int postId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, 'Failed to load post');
    }

    return Post.fromJson(data['data']['post']);
  }

  /// [linkUrl] is only the URL — the server reads the page itself, so the
  /// preview the composer showed is never what gets stored.
  Future<void> createPost(
    String content,
    List<String> imageUrls, {
    String? linkUrl,
  }) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/posts/create'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'content': content,
        'image_urls': imageUrls,
        if (linkUrl != null) 'link_url': linkUrl,
      }),
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiClient.errorFrom(data, 'Failed to create post');
    }
  }

  /// Edits a post's words. Photos and any link card it carries are untouched —
  /// the API ignores anything else this body might hold.
  ///
  /// Returns the saved text rather than the whole post: that is all this screen
  /// can change, and re-parsing a Post here would throw away the mutable
  /// counters the card is already holding.
  Future<String> updatePost(
    int postId,
    String content, {
    String? linkUrl,
  }) async {
    final token = await AuthService().getToken();

    final response = await http.put(
      Uri.parse('${ApiConfig.baseUrl}/posts/update/$postId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'content': content,
        if (linkUrl != null) 'link_url': linkUrl,
      }),
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, 'Failed to update post');
    }

    return data['data']?['post']?['content'] as String? ?? content;
  }

  Future<void> deletePost(int postId) async {
    final token = await AuthService().getToken();

    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/posts/delete/$postId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, 'Failed to delete post');
    }
  }
}
