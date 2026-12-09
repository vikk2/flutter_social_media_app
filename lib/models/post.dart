/// A snapshot of the page behind a link, taken when the post was created.
/// Only [url] is guaranteed — a page that could not be read still leaves a card
/// worth showing, with its host standing in for the title.
class LinkPreview {
  final String url;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? siteName;

  const LinkPreview({
    required this.url,
    this.title,
    this.description,
    this.imageUrl,
    this.siteName,
  });

  factory LinkPreview.fromJson(Map<String, dynamic> json) {
    return LinkPreview(
      url: json['url'] ?? '',
      title: json['title'],
      description: json['description'],
      imageUrl: json['image_url'],
      siteName: json['site_name'],
    );
  }

  /// The host, which every link has, so it can stand in for a missing title.
  String get host {
    final parsed = Uri.tryParse(url);
    final name = parsed?.host ?? '';
    return name.startsWith('www.') ? name.substring(4) : name;
  }
}

class Post {
  final int id;
  final int userId;

  /// Mutable like the tallies: an edit rewrites this in place, so every card
  /// holding this post shows the new words without a refetch.
  String content;
  final List<String> images;
  final DateTime createdAt;
  final String authorUsername;
  final String? authorAvatarUrl;
  int likeCount;
  bool isLiked;
  int commentCount;

  /// Times this post has been shared. Mutable like the other tallies, so the
  /// card can move it the moment a share lands rather than waiting on a refetch.
  int shareCount;

  /// Whether the signed-in user follows this post's author. Mutable so a
  /// follow from one card updates the shared model other screens hold.
  bool isFollowingAuthor;

  /// The other direction: whether the author follows *you*. Their decision, not
  /// yours, so unlike [isFollowingAuthor] nothing flips this locally — it is
  /// what lets a card say "Follow back".
  final bool authorFollowsYou;

  /// The card for the URL in the text, null when the post names none. Mutable
  /// so an edit can swap it without rebuilding the whole post.
  LinkPreview? link;

  Post({
    required this.id,
    required this.userId,
    required this.content,
    required this.images,
    required this.createdAt,
    required this.authorUsername,
    this.authorAvatarUrl,
    required this.likeCount,
    required this.isLiked,
    required this.commentCount,
    this.shareCount = 0,
    this.isFollowingAuthor = false,
    this.authorFollowsYou = false,
    this.link,
  });

  // The backend stores local wall-clock time but serializes it labelled as
  // UTC (e.g. "16:53Z"). Reinterpret those wall-clock parts as local time so
  // "time ago" is correct.
  static DateTime parseLocalWallClock(String raw) {
    final t = DateTime.parse(raw);
    return DateTime(
      t.year,
      t.month,
      t.day,
      t.hour,
      t.minute,
      t.second,
      t.millisecond,
    );
  }

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'],
      userId: json['user_id'],
      content: json['content'],
      images: json['images'] != null ? List<String>.from(json['images']) : [],
      createdAt: parseLocalWallClock(json['created_at']),
      authorUsername: json['author_username'] ?? 'Unknown',
      authorAvatarUrl: json['author_avatar_url'],
      likeCount: json['like_count'] ?? 0,
      isLiked: json['is_liked'] ?? false,
      commentCount: json['comment_count'] ?? 0,
      shareCount: json['share_count'] ?? 0,
      isFollowingAuthor: json['is_following_author'] ?? false,
      authorFollowsYou: json['author_follows_you'] ?? false,
      link: json['link'] != null ? LinkPreview.fromJson(json['link']) : null,
    );
  }
}
