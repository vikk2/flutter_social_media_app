class ArticleComment {
  final int id;
  final int userId;
  final int articleId;
  final String content;

  /// null for a top-level comment
  final int? parentId;
  final String authorUsername;
  final String? authorAvatarUrl;
  final DateTime createdAt;

  ArticleComment({
    required this.id,
    required this.userId,
    required this.articleId,
    required this.content,
    this.parentId,
    required this.authorUsername,
    this.authorAvatarUrl,
    required this.createdAt,
  });

  factory ArticleComment.fromJson(Map<String, dynamic> json) {
    return ArticleComment(
      id: json['id'],
      userId: json['user_id'] ?? 0,
      articleId: json['article_id'] ?? 0,
      content: json['content'] ?? '',
      parentId: json['parent_id'],
      authorUsername: json['author_username'] ?? 'Unknown',
      authorAvatarUrl: json['author_avatar_url'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

/// One article as the list returns it. The body is NOT on this payload — it is
/// the largest column and the list never shows it — so [ArticleDetail] carries
/// it instead.
class Article {
  final int id;
  final String title;
  final String? thumbnailUrl;
  final int authorId;
  final String authorUsername;
  final String? authorFirstName;
  final String? authorLastName;
  final String? authorAvatarUrl;
  final DateTime createdAt;
  final int viewCount;

  // mutable so a screen can flip a like — or add a comment — optimistically
  // and roll it back if the request fails
  int likeCount;
  bool isLiked;
  int commentCount;

  Article({
    required this.id,
    required this.title,
    this.thumbnailUrl,
    required this.authorId,
    required this.authorUsername,
    this.authorFirstName,
    this.authorLastName,
    this.authorAvatarUrl,
    required this.createdAt,
    required this.likeCount,
    required this.isLiked,
    required this.viewCount,
    required this.commentCount,
  });

  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      id: json['id'],
      title: json['title'] ?? '',
      thumbnailUrl: json['thumbnail_url'],
      authorId: json['author_id'] ?? 0,
      authorUsername: json['author_username'] ?? 'Unknown',
      authorFirstName: json['first_name'] ?? json['author_first_name'],
      authorLastName: json['last_name'] ?? json['author_last_name'],
      authorAvatarUrl: json['author_avatar_url'],
      createdAt: DateTime.parse(json['created_at']),
      likeCount: json['like_count'] ?? 0,
      isLiked: json['is_liked'] ?? false,
      viewCount: json['view_count'] ?? 0,
      commentCount: json['comment_count'] ?? 0,
    );
  }
}

/// The detail payload: everything the list carries, plus the body. Comments
/// come from their own endpoint rather than riding along here.
class ArticleDetail extends Article {
  final String content;

  ArticleDetail({
    required super.id,
    required super.title,
    required this.content,
    super.thumbnailUrl,
    required super.authorId,
    required super.authorUsername,
    super.authorFirstName,
    super.authorLastName,
    super.authorAvatarUrl,
    required super.createdAt,
    required super.likeCount,
    required super.isLiked,
    required super.viewCount,
    required super.commentCount,
  });

  factory ArticleDetail.fromJson(Map<String, dynamic> json) {
    return ArticleDetail(
      id: json['id'],
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      thumbnailUrl: json['thumbnail_url'],
      authorId: json['author_id'] ?? 0,
      authorUsername: json['author_username'] ?? 'Unknown',
      authorFirstName: json['first_name'] ?? json['author_first_name'],
      authorLastName: json['last_name'] ?? json['author_last_name'],
      authorAvatarUrl: json['author_avatar_url'],
      createdAt: DateTime.parse(json['created_at']),
      likeCount: json['like_count'] ?? 0,
      isLiked: json['is_liked'] ?? false,
      viewCount: json['view_count'] ?? 0,
      commentCount: json['comment_count'] ?? 0,
    );
  }
}
