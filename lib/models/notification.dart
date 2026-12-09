import 'package:kaifinn_mobile/models/post.dart' show Post;

/// One line in the notifications list: who did what, and where it leads.
class AppNotification {
  final int id;
  final int notificationTypeId;

  /// What was done, in the server's words — "liked your post".
  final String subject;

  /// A comment's excerpt, when there is one.
  final String? description;

  /// Where tapping it should land: "post:42" or "profile:7".
  final String? action;
  final int? postId;
  final DateTime createdAt;

  final int? actorId;
  final String? actorUsername;
  final String? actorAvatarUrl;

  /// Mutable: tapping a row marks it read on the spot, before the request that
  /// confirms it comes back.
  bool isRead;

  AppNotification({
    required this.id,
    required this.notificationTypeId,
    required this.subject,
    this.description,
    this.action,
    this.postId,
    required this.createdAt,
    this.actorId,
    this.actorUsername,
    this.actorAvatarUrl,
    this.isRead = false,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'],
      notificationTypeId: json['notification_type_id'] ?? 0,
      subject: json['subject'] ?? '',
      description: json['description'],
      action: json['action'],
      postId: json['post_id'],
      // the API labels local wall-clock time as UTC; Post already knows the fix
      createdAt: Post.parseLocalWallClock(json['created_at']),
      actorId: json['actor_id'],
      actorUsername: json['actor_username'],
      actorAvatarUrl: json['actor_avatar_url'],
      isRead: json['is_read'] ?? false,
    );
  }
}

/// The list and the badge arrive together — every screen showing one shows the
/// other, and two requests for that would be two chances to disagree.
class NotificationPage {
  final List<AppNotification> notifications;
  final int unreadCount;

  const NotificationPage({
    required this.notifications,
    required this.unreadCount,
  });
}

/// Matches pkg/constants/notification.go.
class NotificationType {
  static const int like = 1;
  static const int comment = 2;
  static const int follow = 3;
  static const int share = 4;
  static const int reply = 5;
  static const int mention = 6;
}
