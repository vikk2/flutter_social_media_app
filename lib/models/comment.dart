class Comment {
  final int id;
  final int userId;
  final int postId;
  final String content;
  final DateTime createdAt;
  final String authorUsername;
  final String? authorAvatarUrl;

  /// Null on a top-level comment; set on a reply to the comment it hangs off.
  final int? parentId;

  /// Only meaningful on a top-level comment. Mutable so posting a reply can
  /// bump it without refetching the whole list.
  int replyCount;

  Comment({
    required this.id,
    required this.userId,
    required this.postId,
    required this.content,
    required this.createdAt,
    required this.authorUsername,
    this.authorAvatarUrl,
    this.parentId,
    this.replyCount = 0,
  });

  // The backend stores local wall-clock time but serializes it labelled as
  // UTC (e.g. "16:53Z"). Reinterpret those wall-clock parts as local time so
  // "time ago" is correct.
  static DateTime _parseLocalWallClock(String raw) {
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

  factory Comment.fromJSON(Map<String, dynamic> json) {
    return Comment(
      id: json['id'],
      userId: json['user_id'],
      postId: json['post_id'],
      content: json['content'],
      createdAt: _parseLocalWallClock(json['created_at']),
      authorUsername: json['author_username'] ?? 'Unknown',
      authorAvatarUrl: json['author_avatar_url'],
      parentId: json['parent_id'],
      replyCount: json['reply_count'] ?? 0,
    );
  }
}
