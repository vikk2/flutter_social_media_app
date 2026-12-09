import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart';
import 'package:kaifinn_mobile/services/comment_service.dart';
import 'package:kaifinn_mobile/services/likes_service.dart';
import 'package:kaifinn_mobile/services/share_service.dart';
import 'package:kaifinn_mobile/widgets/post/share_actions.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/post/comment_composer.dart';
import 'package:kaifinn_mobile/widgets/post/heart_icon.dart';
import 'package:kaifinn_mobile/widgets/post/post_actions.dart';
import '../../models/post.dart';
import '../../models/comment.dart';
import '../../models/user.dart';
import '../../widgets/post/post_card.dart';

// Bigger than the feed card's icons: the detail screen's bar is the only place
// to like or comment, so its targets carry more weight.
const double _kActionIconSize = 28;

class PostDetailScreen extends StatefulWidget {
  final Post post;

  /// Set when the post was opened from someone's Shares tab: who put it there,
  /// and when. Null everywhere else, and the header is then left off entirely —
  /// a post reached from the feed has no one share to attribute it to.
  final SharedBy? sharedBy;

  const PostDetailScreen({required this.post, this.sharedBy, super.key});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  List<Comment> comments = [];
  bool isLoading = true;
  String error = '';
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  bool isSubmitting = false;
  int? _currentUserId;

  late bool isLiked = widget.post.isLiked;
  late int likeCount = widget.post.likeCount;
  bool isLikeLoading = false;

  /// The people behind the avatars in the engagement summary.
  List<User> likers = [];

  /// The field is only in the tree once the comment action is tapped, so the
  /// post itself gets the whole screen until you actually want to write.
  bool showCommentInput = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
    _loadCurrentUser();
    _loadLikers();
    _commentFocus.addListener(_onCommentFocusChange);
  }

  // Dismissing the keyboard puts the field away again, unless there is a draft
  // in it worth keeping.
  void _onCommentFocusChange() {
    if (!_commentFocus.hasFocus &&
        showCommentInput &&
        _commentController.text.trim().isEmpty) {
      setState(() => showCommentInput = false);
    }
  }

  /// Put the field away on purpose — the close button, or a tap on the post
  /// behind it. Unlike losing focus, this drops whatever was typed.
  void _closeCommentInput() {
    _commentFocus.unfocus();
    _commentController.clear();
    setState(() => showCommentInput = false);
  }

  void _openCommentInput() {
    setState(() => showCommentInput = true);
    // The field doesn't exist until this frame is built, so focus it after.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _commentFocus.requestFocus(),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocus.removeListener(_onCommentFocusChange);
    _commentFocus.dispose();
    super.dispose();
  }

  /// Optimistic, like the feed card: flip straight away and roll back if the
  /// request fails, so the tap never waits on the network.
  Future<void> _toggleLike() async {
    if (isLikeLoading) return;

    final previousLiked = isLiked;
    final previousCount = likeCount;

    setState(() {
      isLiked = !isLiked;
      likeCount += isLiked ? 1 : -1;
      isLikeLoading = true;
    });
    _syncToPost();

    try {
      final result = await LikesService().toggleLike(widget.post.id);
      if (!mounted) return;
      setState(() {
        isLiked = result['liked'];
        likeCount = result['like_count'];
      });
      _syncToPost();
      // Your own avatar joins or leaves the row.
      _loadLikers();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLiked = previousLiked;
        likeCount = previousCount;
      });
      _syncToPost();
    } finally {
      if (mounted) setState(() => isLikeLoading = false);
    }
  }

  // The list holds top-level comments only, so the post's total has to add
  // each one's replies back in.
  void _syncCommentCount() {
    widget.post.commentCount = comments.fold(
      0,
      (total, comment) => total + 1 + comment.replyCount,
    );
  }

  /// Deleting a comment takes its replies with it, server-side and here.
  Future<void> _deleteComment(Comment comment) async {
    final confirmed = await confirmDeleteComment(context);
    if (confirmed != true || !mounted) return;

    try {
      await CommentService().deleteComment(comment.id);
      if (!mounted) return;
      setState(() {
        comments.remove(comment);
        widget.post.commentCount -= 1 + comment.replyCount;
      });
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(
        context,
        'Failed to delete comment',
        tone: NeuSnackTone.error,
      );
    }
  }

  /// Opens a comment's thread. The sheet reports what changed while it was
  /// open, so the list catches up without refetching.
  Future<void> _openDiscussion(Comment comment) async {
    final result = await DiscussionSheet.show(context, comment);
    if (!mounted) return;

    setState(() {
      // Deleting the comment inside its own thread closes the sheet and lands
      // back here, where it still has to leave the list.
      if (result?.commentDeleted ?? false) comments.remove(comment);
      // The sheet has already written its replies onto the comment; this picks
      // the change up however the sheet was closed, dismissal included.
      _syncCommentCount();
    });
  }

  // Quiet on failure: the summary just falls back to showing no avatars.
  Future<void> _loadLikers() async {
    try {
      final result = await LikesService().getLikers(widget.post.id);
      if (!mounted) return;
      setState(() => likers = result);
    } catch (_) {}
  }

  /// The share this screen was opened through is gone. Nothing here depends on
  /// it any more, so pop back to the list that no longer holds it.
  void _onUnshared() {
    if (!mounted) return;
    Navigator.pop(context, 'unshared');
  }

  /// The sheet writes the new count straight onto the post, which is the same
  /// object the feed holds, so the card behind is already up to date on return.
  Future<void> _sharePost() async {
    await showShareActions(
      context,
      post: widget.post,
      sharedToProfile: ShareStore.get(widget.post.id) ?? false,
    );
    if (!mounted) return;
    setState(() {});
  }

  // Keep the shared Post model in sync so the feed shows the change on return.
  void _syncToPost() {
    widget.post.isLiked = isLiked;
    widget.post.likeCount = likeCount;
  }

  // action bar
  Widget _actionBar() {
    final inset = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(12, 6, 12, 0 + inset),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        // space between each icon action
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _DetailAction(
            onTap: _toggleLike,
            // the heart is the one that carries its state in colour, so its
            // tally follows it rather than staying black beside a red icon
            count: likeCount,
            color: isLiked ? Colors.red : Colors.black87,
            icon: HeartIcon(
              filled: isLiked,
              color: isLiked ? Colors.red : Colors.black87,
              size: _kActionIconSize,
            ),
          ),
          _DetailAction(
            onTap: _openCommentInput,
            // the list below is the source of truth for this one — see
            // _syncCommentCount, which counts replies in too
            count: widget.post.commentCount,
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedMessage02,
              size: _kActionIconSize,
              color: Colors.black87,
              strokeWidth: 1.8,
            ),
          ),
          _DetailAction(
            onTap: _sharePost,
            count: widget.post.shareCount,
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedShare04,
              size: _kActionIconSize,
              color: Colors.black87,
              strokeWidth: 1.8,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadComments() async {
    setState(() {
      isLoading = true;
      error = '';
    });
    try {
      final result = await CommentService().getComments(widget.post.id);
      setState(() {
        comments = result;
        isLoading = false;
      });
      _syncCommentCount(); // sync to feed
    } catch (e) {
      setState(() {
        error = 'Failed to load comments';
        isLoading = false;
      });
    }
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    setState(() => isSubmitting = true);
    try {
      final newComment = await CommentService().createComment(
        widget.post.id,
        text,
      );
      setState(() {
        comments.add(newComment);
        _commentController.clear();
        showCommentInput = false;
      });
      // Clearing the field first means the focus listener sees an empty draft,
      // so this doesn't fight with it over hiding the bar.
      _commentFocus.unfocus();
      _syncCommentCount(); // sync to feed
    } catch (e) {
      if (mounted) {
        showNeuSnack(
          context,
          'Failed to post comment',
          tone: NeuSnackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await UserService().getProfile();
      setState(() {
        _currentUserId = user.id;
      });
    } catch (_) {}
  }

  /// The app bar's one menu.
  ///
  /// Reached through a share, it offers actions on the *share*; reached any
  /// other way, the ordinary post menu the feed card's ⋯ opens. Either way
  /// it's the only ⋯ on the screen — two menus a few points apart, one for the
  /// post and one for the share, is a distinction the reader has to guess at.
  void _showActions() {
    final sharedBy = widget.sharedBy;

    if (sharedBy != null) {
      showSharedByActions(
        context,
        post: widget.post,
        sharedBy: sharedBy,
        isMine: sharedBy.userId == _currentUserId,
        onUnshared: _onUnshared,
      );
      return;
    }

    showPostActions(
      context,
      post: widget.post,
      currentUserId: _currentUserId,
      // Nothing left to show once the post is gone: leave, and tell the feed
      // behind us to drop it.
      onDeleted: () {
        if (mounted) Navigator.pop(context, 'deleted');
      },
      // the post object is already rewritten; this just repaints it
      onEdited: () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            color: Colors.black87,
            size: 24,
            strokeWidth: 2,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Post',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _showActions,
            tooltip: 'Post options',
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedMoreHorizontal,
              color: Colors.black87,
              strokeWidth: 1.8,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            // Tapping the post or the comments closes the field again.
            // Translucent so the comments underneath still take their own taps.
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: showCommentInput ? _closeCommentInput : null,
              child: ListView(
                children: [
                  // Above the card, not inside it: this is who put the post
                  // here, which is a different claim from who wrote it.
                  if (widget.sharedBy != null)
                    _SharedByHeader(sharedBy: widget.sharedBy!),

                  // reuse the card at the top, without the action row
                  PostCard(post: widget.post, showActions: false),

                  const SizedBox(height: 8),

                  // Likes engagement summary
                  _EngagementSummary(likeCount: likeCount, likers: likers),

                  // Comments count section (same style as the like section)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _SummarySection(
                      label: comments.length == 1
                          ? '1 comment'
                          : '${comments.length} comments',
                      showAvatars: false,
                    ),
                  ),

                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          error,
                          style: GoogleFonts.poppins(color: Colors.blueGrey),
                        ),
                      ),
                    )
                  else if (comments.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          // Small enough that the artwork doesn't take over a
                          // section that is only saying "nothing here yet" —
                          // the words are what the reader acts on.
                          Image.asset(
                            'assets/images/comment.png',
                            width: 110,
                            // The source is 6250px wide. Decoding it whole to
                            // paint 110 would cost well over a hundred
                            // megabytes of bitmap.
                            cacheWidth: 330,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No comments yet',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Be the first to comment',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...comments.map(
                      (comment) => Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: CommentCard(
                          comment: comment,
                          onTap: () => _openDiscussion(comment),
                          currentUserId: _currentUserId,
                          onDelete: () => _deleteComment(comment),
                        ),
                      ),
                    ),

                  // room for the input bar, only while it is there
                  SizedBox(height: showCommentInput ? 80 : 16),
                ],
              ),
            ),
          ),

          // The field replaces the bar rather than stacking on top of it.
          if (!showCommentInput) _actionBar(),

          // comment input bar — only while writing, see [showCommentInput]
          if (showCommentInput)
            CommentComposer(
              controller: _commentController,
              focusNode: _commentFocus,
              hintText: 'Add a comment...',
              isSubmitting: isSubmitting,
              onSubmit: _submitComment,
            ),
        ],
      ),
    );
  }
}

/// "X shared this" — the strip above a post opened from someone's Shares tab.
class _SharedByHeader extends StatelessWidget {
  final SharedBy sharedBy;

  const _SharedByHeader({required this.sharedBy});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: sharedBy.userId),
              ),
            ),
            child: Row(
              children: [
                AvatarImage(url: sharedBy.avatarUrl, radius: 12),
                const SizedBox(width: 8),
                Text(
                  sharedBy.username,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'shared this · ${_timeAgo(sharedBy.sharedAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontSize: 12, color: kTextMuted),
            ),
          ),
        ],
      ),
    );
  }

  // Same shape as the card's own stamp, so the two lines read as one clock.
  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 7) return '${date.day}/${date.month}/${date.year}';
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}

// detail action like, comment, share: with icon and tap
class _DetailAction extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;

  /// The tally beside the icon. Shown even at zero: a bar that grows a number
  /// only once someone acts makes the row jump, and "0" is an answer.
  final int count;

  /// Colour for the number, so it can follow an icon that changes with state.
  final Color color;

  const _DetailAction({
    required this.icon,
    required this.onTap,
    required this.count,
    this.color = Colors.black87,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 6),
            Text(
              '$count',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
                // the width of a digit does not change with the digit, so the
                // icons beside them stay put as a count ticks over
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// like summary
class _EngagementSummary extends StatelessWidget {
  final int likeCount;
  final List<User> likers;

  const _EngagementSummary({required this.likeCount, required this.likers});

  @override
  Widget build(BuildContext context) {
    // The real people who liked it, a few at a time. Their avatars can still be
    // null — that's a user who hasn't set one, and AvatarImage has a default.
    final likeAvatars = likers.take(3).map((u) => u.avatarUrl).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        children: [
          _SummarySection(
            label: likeCount == 1 ? '1 like' : '$likeCount likes',
            avatars: likeAvatars,
            total: likeCount,
          ),
        ],
      ),
    );
  }
}

class _SummarySection extends StatelessWidget {
  final String label;
  final List<String?> avatars;
  final int total;
  final bool showAvatars;

  const _SummarySection({
    required this.label,
    this.avatars = const [],
    this.total = 0,
    this.showAvatars = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        // The surface palette's shade, so the rule sits with the rest of the app.
        const Divider(height: 1, color: kNeuShadow),
        if (!showAvatars) const SizedBox(height: 4),
        if (showAvatars) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              if (avatars.isEmpty)
                Text(
                  'No one yet',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                )
              else
                _AvatarStack(avatars: avatars),
              if (total > avatars.length) ...[
                const SizedBox(width: 8),
                Text(
                  '...more',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

// Overlapping row of small avatars.
class _AvatarStack extends StatelessWidget {
  final List<String?> avatars;
  static const double _size = 30;
  static const double _overlap = 20;

  const _AvatarStack({required this.avatars});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _size,
      width: avatars.isEmpty ? 0 : _size + (avatars.length - 1) * _overlap,
      child: Stack(
        children: [
          for (int i = 0; i < avatars.length; i++)
            Positioned(
              left: i * _overlap,
              child: AvatarImage(url: avatars[i], radius: _size / 2),
            ),
        ],
      ),
    );
  }
}
