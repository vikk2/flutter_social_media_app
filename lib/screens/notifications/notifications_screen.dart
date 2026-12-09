import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/notification_store.dart';
import 'package:kaifinn_mobile/models/notification.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/screens/posts/post_detail_screen.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/services/notification_service.dart';
import 'package:kaifinn_mobile/services/posts_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// What happened while you were away.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _rows = [];
  bool _loading = true;
  String _error = '';

  /// Whether you follow each actor, by user id. Null while unknown — the row
  /// shows no button until the answer arrives, because "Follow" and "Following"
  /// are different claims and guessing means correcting it a moment later in
  /// front of the user.
  final Map<int, bool> _following = {};

  /// Whether that actor STILL follows you. Their decision, not yours, and it
  /// can change after the notification was written: someone follows you, you
  /// follow back, they unfollow. The row then offers "Follow", not "Follow
  /// back" — there is nothing left to follow back.
  final Map<int, bool> _followsYou = {};

  /// Ids with a toggle in flight, so a second tap cannot race the first.
  final Set<int> _followBusy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      final page = await NotificationService().getNotifications();
      if (!mounted) return;
      setState(() {
        _rows = page.notifications;
        _loading = false;
      });
      // the badge follows the server's count, not our arithmetic
      NotificationStore.set(page.unreadCount);
      _loadFollowState();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load notifications';
        _loading = false;
      });
    }
  }

  /// Removes it from the list at once, then tells the server. A swipe is a
  /// deliberate act, and asking someone to wait for a round trip to see their
  /// own gesture take effect makes the app feel slow.
  /// One request per distinct person who followed you, not per row: the same
  /// actor can appear more than once, and the notification payload does not
  /// carry follow state.
  Future<void> _loadFollowState() async {
    final actors = _rows
        .where((r) => r.notificationTypeId == NotificationType.follow)
        .map((r) => r.actorId)
        .whereType<int>()
        .toSet();

    for (final id in actors) {
      // What another screen already learned paints the button sooner, but it
      // only knows whether YOU follow THEM — never whether they still follow
      // you — so the request goes out either way.
      final cached = FollowStore.get(id);
      if (cached != null && mounted) {
        setState(() => _following[id] = cached);
      }

      try {
        final stats = await FollowService().getStats(id);
        if (!mounted) return;
        setState(() {
          _following[id] = stats.isFollowing;
          _followsYou[id] = stats.followsYou;
        });
        FollowStore.set(id, stats.isFollowing);
      } catch (_) {
        // no button rather than a wrong one
      }
    }
  }

  Future<void> _toggleFollow(int actorId) async {
    if (_followBusy.contains(actorId)) return;

    final previous = _following[actorId] ?? false;
    setState(() {
      _followBusy.add(actorId);
      _following[actorId] = !previous;
    });
    // published straight away, so this person's cards elsewhere flip with it
    FollowStore.set(actorId, !previous);

    try {
      final following = await FollowService().toggleFollow(actorId);
      if (!mounted) return;
      // the server decides where we landed, not the optimistic guess
      setState(() => _following[actorId] = following);
      FollowStore.set(actorId, following);
    } catch (_) {
      if (!mounted) return;
      setState(() => _following[actorId] = previous);
      FollowStore.set(actorId, previous);
    } finally {
      if (mounted) setState(() => _followBusy.remove(actorId));
    }
  }

  Future<void> _delete(AppNotification row) async {
    setState(() => _rows.remove(row));
    if (!row.isRead) NotificationStore.decrement();

    try {
      await NotificationService().delete(row.id);
    } catch (_) {
      // the next load will bring it back if the server disagreed
    }
  }

  Future<void> _open(AppNotification row) async {
    if (!row.isRead) {
      setState(() => row.isRead = true);
      NotificationStore.decrement();
      NotificationService().markRead(row.id).catchError((_) {});
    }

    final action = row.action ?? '';
    final parts = action.split(':');
    if (parts.length != 2) return;

    final id = int.tryParse(parts[1]);
    if (id == null) return;

    if (parts[0] == 'profile') {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfileScreen(userId: id)),
      );
      return;
    }

    if (parts[0] == 'post') {
      // the notification carries an id, not the post — fetch it, since the
      // detail screen needs the whole thing
      try {
        final Post post = await PostsService().getPostById(id);
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PostDetailScreen(post: post)),
        );
      } catch (_) {
        if (!mounted) return;
        showNeuSnack(
          context,
          'That post is no longer available',
          tone: NeuSnackTone.info,
          aboveNav: false,
        );
      }
    }
  }

  /// The sentence a row reads as: the actor's name, then the server's verb
  /// ("liked your post").
  ///
  /// Only the NAME is bold. Bolding the whole line for unread rows made every
  /// unread notification shout; the name is the part being scanned for, and
  /// unread is already said by the wash and the dot.
  TextSpan _line(AppNotification row) {
    final who = row.actorUsername ?? 'Someone';

    return TextSpan(
      style: GoogleFonts.poppins(
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w400,
        color: Colors.black87,
      ),
      children: [
        TextSpan(
          text: who,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: ' ${row.subject}'),
      ],
    );
  }

  IconData _icon(int type) {
    switch (type) {
      case NotificationType.like:
        return Icons.favorite_rounded;
      case NotificationType.comment:
      case NotificationType.reply:
        return Icons.mode_comment_rounded;
      case NotificationType.mention:
        return Icons.alternate_email_rounded;
      case NotificationType.share:
        return Icons.repeat_rounded;
      case NotificationType.follow:
        return Icons.person_add_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _iconColour(int type) {
    switch (type) {
      case NotificationType.like:
        return const Color(0xFFE53935);
      case NotificationType.follow:
        return const Color(0xFF2E7D32);
      default:
        return _kBrandBlue;
    }
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inDays >= 7) return '${(diff.inDays / 7).floor()}w ago';
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kNeuSurface,
      appBar: AppBar(
        backgroundColor: kNeuSurface,
        elevation: 0,
        title: Text(
          'Activity',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ),
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error.isNotEmpty) {
      return _centred(_error);
    }

    if (_rows.isEmpty) {
      return _centred('Nothing here yet.');
    }

    return ListView.separated(
      // AlwaysScrollable so pull-to-refresh works on the short states too
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _rows.length,
      separatorBuilder: (_, _) =>
          Divider(height: 1, indent: 76, color: Colors.grey.shade200),
      itemBuilder: (context, index) {
        final row = _rows[index];

        return Dismissible(
          // by id, not index: a key tied to position makes the list dismiss
          // the wrong row once one has gone
          key: ValueKey(row.id),
          // one direction only — swiping right is how iOS goes back, and a
          // list that eats that gesture is a list people get stuck in
          direction: DismissDirection.endToStart,
          background: _deleteBackground(),
          onDismissed: (_) => _delete(row),
          child: _row(row),
        );
      },
    );
  }

  /// Follow, Follow back, or Following.
  ///
  /// "Follow back" is a reply to something still true — they follow you. If
  /// they have since unfollowed, that offer would be a lie, so it reads
  /// "Follow" instead. Once you follow them it says "Following", and taking it
  /// back is a tap away, which is why the button stays on the row rather than
  /// disappearing.
  Widget _followButton(int actorId) {
    final following = _following[actorId] ?? false;
    final followsYou = _followsYou[actorId] ?? false;
    final busy = _followBusy.contains(actorId);

    final label = following
        ? 'Following'
        : followsYou
        ? 'Follow back'
        : 'Follow';

    return GestureDetector(
      onTap: busy ? null : () => _toggleFollow(actorId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: following ? Colors.transparent : _kBrandBlue,
          borderRadius: BorderRadius.circular(999),
          border: following ? Border.all(color: Colors.grey.shade400) : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: following ? Colors.grey.shade700 : Colors.white,
          ),
        ),
      ),
    );
  }

  /// Revealed as the row slides off. Right-aligned, so the icon appears from
  /// under the edge the finger is heading towards.
  Widget _deleteBackground() {
    return Container(
      color: const Color(0xFFE53935),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
    );
  }

  Widget _centred(String message) {
    // a scroll view, or there is nothing for pull-to-refresh to hold on to
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.3),
        Center(
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: Colors.blueGrey),
          ),
        ),
      ],
    );
  }

  Widget _row(AppNotification row) {
    return InkWell(
      onTap: () => _open(row),
      child: Container(
        // unread rows carry a wash of brand blue, which is the only thing
        // separating "new" from "seen" in a list of otherwise identical lines
        color: row.isRead
            ? Colors.transparent
            : _kBrandBlue.withValues(alpha: 0.05),
        child: Stack(
          children: [
            // The dot lives in the left gutter, OUT OF THE ROW'S FLOW. As a
            // child of the Row it took a column of its own and pushed the
            // avatar in, so notification rows no longer lined up with the
            // avatars on every other screen.
            if (!row.isRead)
              Positioned(
                left: 6,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: _kBrandBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    children: [
                      AvatarImage(url: row.actorAvatarUrl, radius: 22),
                      // the action, small, over the corner of the face that did it
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: _iconColour(row.notificationTypeId),
                            shape: BoxShape.circle,
                            border: Border.all(color: kNeuSurface, width: 1.5),
                          ),
                          child: Icon(
                            _icon(row.notificationTypeId),
                            size: 10,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(_line(row)),
                        if ((row.description ?? '').isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            row.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 3),
                        Text(
                          _timeAgo(row.createdAt),
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (row.notificationTypeId == NotificationType.follow &&
                      row.actorId != null &&
                      _followsYou.containsKey(row.actorId))
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: _followButton(row.actorId!),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The bell, with its unread badge. Lives here so any app bar can use it.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: NotificationStore.unread,
      builder: (context, unread, _) {
        return Stack(
          alignment: Alignment.center,
          children: [
            IconButton(
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedNotification01,
                color: Colors.black87,
                strokeWidth: 1.8,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
            if (unread > 0)
              Positioned(
                top: 8,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(minWidth: 16),
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE53935),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: kNeuSurface, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      // past 99 the number stops being useful and starts
                      // breaking the badge's shape
                      unread > 99 ? '99+' : '$unread',
                      style: GoogleFonts.poppins(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
