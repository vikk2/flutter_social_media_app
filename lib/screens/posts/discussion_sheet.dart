import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/models/comment.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/comment_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/post/comment_composer.dart';
import 'package:kaifinn_mobile/widgets/post/comment_text.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const _kBrandBlue = Color(0xFF00003C);

/// What a closed [DiscussionSheet] hands back, so the comment list behind it
/// can catch up without refetching.
///
/// Reply counts are NOT reported here: the sheet writes them straight onto the
/// [Comment] it was given, which is the same instance the list holds. Swiping
/// the sheet away or tapping outside it closes the route with a null result,
/// so anything carried in this object would be lost on those paths.
class DiscussionResult {
  /// The comment the thread hangs off was deleted — drop it from the list.
  final bool commentDeleted;

  const DiscussionResult({this.commentDeleted = false});
}

/// A comment and its replies, the mobile form of the web app's discussion
/// modal: the comment it hangs off at the top, then the replies, then a field
/// to add one.
class DiscussionSheet extends StatefulWidget {
  final Comment comment;

  const DiscussionSheet({required this.comment, super.key});

  /// Opens the sheet and resolves once it closes.
  static Future<DiscussionResult?> show(BuildContext context, Comment comment) {
    return showModalBottomSheet<DiscussionResult>(
      context: context,
      isScrollControlled: true, // so it can grow with the keyboard
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DiscussionSheet(comment: comment),
    );
  }

  @override
  State<DiscussionSheet> createState() => _DiscussionSheetState();
}

class _DiscussionSheetState extends State<DiscussionSheet> {
  final _replyController = TextEditingController();
  final _replyFocus = FocusNode();

  List<Comment> replies = [];
  bool isLoading = true;
  bool isSubmitting = false;

  int? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadReplies();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await UserAvatar.currentUser();
      if (!mounted) return;
      setState(() => _currentUserId = user.id);
    } catch (_) {}
  }

  /// Deleting the comment the thread hangs off leaves nothing to show, so the
  /// sheet closes and tells the post detail to drop it from the list.
  Future<void> _deleteParent() async {
    final confirmed = await confirmDeleteComment(context);
    if (confirmed != true || !mounted) return;

    try {
      await CommentService().deleteComment(widget.comment.id);
      if (!mounted) return;
      Navigator.pop(context, const DiscussionResult(commentDeleted: true));
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(
        context,
        'Failed to delete comment',
        tone: NeuSnackTone.error,
      );
    }
  }

  Future<void> _deleteReply(Comment reply) async {
    final confirmed = await confirmDeleteComment(context);
    if (confirmed != true) return;

    try {
      await CommentService().deleteComment(reply.id);
      if (!mounted) return;
      setState(() {
        replies.remove(reply);
        widget.comment.replyCount--;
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

  @override
  void dispose() {
    _replyController.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  Future<void> _loadReplies() async {
    try {
      final result = await CommentService().getReplies(widget.comment.id);
      if (!mounted) return;
      setState(() {
        replies = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> _submitReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || isSubmitting) return;

    // Drop the keyboard so the reply you just sent is what you see land,
    // rather than it appearing behind the keyboard.
    FocusScope.of(context).unfocus();

    setState(() => isSubmitting = true);
    try {
      final reply = await CommentService().createComment(
        widget.comment.postId,
        text,
        parentId: widget.comment.id,
      );
      if (!mounted) return;
      setState(() {
        replies.add(reply);
        widget.comment.replyCount++;
        _replyController.clear();
      });
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(context, 'Failed to post reply', tone: NeuSnackTone.error);
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  String get _replyLabel {
    final count = replies.length;
    return count == 1 ? '1 REPLY' : '$count REPLIES';
  }

  @override
  Widget build(BuildContext context) {
    final comment = widget.comment;

    return Padding(
      // Lifts the reply field above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        // Tall enough to feel like its own screen without hiding the post.
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            _header(comment),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  CommentCard(
                    comment: comment,
                    showChevron: false,
                    currentUserId: _currentUserId,
                    onDelete: _deleteParent,
                  ),
                  const SizedBox(height: 20),
                  _repliesDivider(),
                  const SizedBox(height: 12),
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (replies.isEmpty)
                    Text(
                      'No replies yet. Start the discussion.',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    )
                  else
                    for (final reply in replies)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CommentCard(
                          comment: reply,
                          showChevron: false,
                          currentUserId: _currentUserId,
                          onDelete: () => _deleteReply(reply),
                          onReply: () => _mentionReply(reply),
                        ),
                      ),
                ],
              ),
            ),
            _replyBar(comment),
          ],
        ),
      ),
    );
  }

  // header ក្នុង discussion sheet
  Widget _header(Comment comment) {
    final count = replies.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedArrowLeft01,
              strokeWidth: 1.8,
            ),
            color: Colors.grey.shade700,
            tooltip: 'Back to post',
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Discussion',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'with ${comment.authorUsername} · '
                  '$count ${count == 1 ? 'reply' : 'replies'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // "0 REPLIES ───────"
  Widget _repliesDivider() {
    return Row(
      children: [
        Text(
          _replyLabel,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Divider(height: 1, color: Colors.grey.shade300)),
      ],
    );
  }

  /// Answers one reply by naming its author.
  ///
  /// Replies are FLAT — a reply to a reply still hangs off the root comment —
  /// so the @name is what says who is being answered. It is also what raises
  /// the notification: without it, only the root commenter hears anything.
  void _mentionReply(Comment reply) {
    final name = reply.authorUsername;
    final text = _replyController.text;

    // Already named? Then nothing to add — one mention per person is enough,
    // and the server notifies them once however many times they appear.
    //
    // Checked ANYWHERE in the text, not just at the start: answering two
    // people means two names, and a startsWith test would silently drop the
    // second one.
    final already = RegExp(
      '@${RegExp.escape(name)}(?![a-zA-Z0-9_.])',
      caseSensitive: false,
    ).hasMatch(text);

    if (!already) {
      // appended, not prepended: names accumulate in the order they were
      // added, and the words already typed keep their place
      final separator = text.isEmpty || text.endsWith(' ') ? '' : ' ';
      _replyController.text = '$text$separator@$name ';
    }

    _replyController.selection = TextSelection.fromPosition(
      TextPosition(offset: _replyController.text.length),
    );
    _replyFocus.requestFocus();
  }

  // reply bar
  Widget _replyBar(Comment comment) {
    return CommentComposer(
      controller: _replyController,
      focusNode: _replyFocus,
      hintText: 'Reply to ${comment.authorUsername}...',
      isSubmitting: isSubmitting,
      onSubmit: _submitReply,
    );
  }
}

/// Red for the action that can't be taken back — delete and report both use it.
const _kDestructive = Color(0xFFE53935);

/// The neumorphic confirm card: extruded icon disc, question, explanation, then
/// a cancel/confirm pair.
///
/// Every confirm in the sheet goes through here so they stay one shape — only
/// the icon and wording change between them.
Future<bool?> neuConfirmDialog(
  BuildContext context, {
  required List<List<dynamic>> icon,
  required String title,
  required String message,
  required String confirmLabel,

  /// Defaults to the destructive red. Pass the brand blue for a confirmation
  /// that isn't about losing something.
  Color? tint,
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      // The card paints its own kNeuSurface panel; anything Material draws
      // under it would sit behind that as a second, differently-coloured card.
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        decoration: BoxDecoration(
          color: kNeuSurface,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: kNeuSurface,
                shape: BoxShape.circle,
                boxShadow: neuExtruded(distance: 4, blur: 8),
              ),
              child: HugeIcon(
                icon: icon,
                size: 22,
                color: tint ?? _kDestructive,
                strokeWidth: 1.8,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2E3440),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                height: 1.4,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _NeuDialogButton(
                    label: 'Cancel',
                    color: Colors.grey.shade700,
                    onTap: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _NeuDialogButton(
                    label: confirmLabel,
                    color: tint ?? _kDestructive,
                    bold: true,
                    onTap: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Says something and waits for you to acknowledge it — the same card as
/// [neuConfirmDialog] with one button instead of two.
Future<void> neuMessageDialog(
  BuildContext context, {
  required List<List<dynamic>> icon,
  required String title,
  required String message,
  String buttonLabel = 'Done',
  Color tint = const Color(0xFF00003C),

  /// A Lottie under assets/animations. Given one, it stands in for [icon] —
  /// the same animation the web dialog plays.
  String? animation,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        decoration: BoxDecoration(
          color: kNeuSurface,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (animation != null)
              Lottie.asset(animation, width: 96, height: 96, repeat: false)
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kNeuSurface,
                  shape: BoxShape.circle,
                  boxShadow: neuExtruded(distance: 4, blur: 8),
                ),
                child: HugeIcon(
                  icon: icon,
                  size: 22,
                  color: tint,
                  strokeWidth: 1.8,
                ),
              ),
            SizedBox(height: animation != null ? 6 : 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2E3440),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                height: 1.4,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            _NeuDialogButton(
              label: buttonLabel,
              color: tint,
              bold: true,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}

// delete comment card
Future<bool?> confirmDeleteComment(BuildContext context) {
  return neuConfirmDialog(
    context,
    icon: HugeIcons.strokeRoundedDelete02,
    title: 'Delete comment?',
    message: 'This comment and any replies to it will be removed.',
    confirmLabel: 'Delete',
  );
}

class _NeuDialogButton extends StatefulWidget {
  final String label;
  final Color color;
  final bool bold;
  final VoidCallback onTap;

  const _NeuDialogButton({
    required this.label,
    required this.color,
    required this.onTap,
    this.bold = false,
  });

  @override
  State<_NeuDialogButton> createState() => _NeuDialogButtonState();
}

class _NeuDialogButtonState extends State<_NeuDialogButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final label = Center(
      child: Text(
        widget.label,
        style: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: widget.bold ? FontWeight.w600 : FontWeight.w500,
          color: widget.color,
        ),
      ),
    );

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: SizedBox(
        height: 46,
        child: _pressed
            // The well has no padding of its own: the SizedBox already fixes
            // the height, so the two states stay the same size and the row
            // doesn't twitch on press.
            ? NeuInset(
                radius: 14,
                depth: 5,
                padding: EdgeInsets.zero,
                child: label,
              )
            : DecoratedBox(
                decoration: neuCard(radius: 14, distance: 4, blur: 9),
                child: label,
              ),
      ),
    );
  }
}

/// One comment as a card: avatar, name and time on a row, the text below.
///
/// The web app hangs the avatar outside the card; on mobile there isn't the
/// width to spare, so it sits inside with the name.
class CommentCard extends StatelessWidget {
  final Comment comment;

  // button arrow ខាងស្ដាំ
  final bool showChevron;

  final VoidCallback? onTap;

  // delete បានតែរបស់ខ្លូនឯង
  final int? currentUserId;
  final VoidCallback? onDelete;

  /// Offered on replies inside a thread: answering one names its author, since
  /// replies are flat and the @name is what says who is being answered.
  final VoidCallback? onReply;

  const CommentCard({
    required this.comment,
    this.showChevron = true,
    this.onTap,
    this.currentUserId,
    this.onReply,
    this.onDelete,
    super.key,
  });

  bool get _canDelete => onDelete != null && comment.userId == currentUserId;

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(userId: comment.userId),
      ),
    );
  }

  bool get _isMine => comment.userId == currentUserId;

  /// The actions live in a bottom sheet rather than a dropdown: within thumb
  /// reach, and each row has space for an icon and a line of explanation.
  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // grab handle, ប្រាប់ទៅuserថាអាច swipe ban
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // copy text
            ActionSheetRow(
              icon: HugeIcons.strokeRoundedCopy01,
              label: 'Copy text',
              onTap: () {
                Navigator.pop(sheetContext);
                Clipboard.setData(ClipboardData(text: comment.content));
                showNeuSnack(context, 'Comment copied');
              },
            ),
            // មិនអាច report comment ខ្លូនឯងបាន
            // Withheld until we know who is signed in, so it never flashes up
            // on your own comment while that lookup is in flight.
            if (currentUserId != null && !_isMine)
              ActionSheetRow(
                icon: HugeIcons.strokeRoundedFlag02,
                label: 'Report',
                onTap: () {
                  Navigator.pop(sheetContext);
                  _report(context);
                },
              ),
            if (_canDelete)
              ActionSheetRow(
                icon: HugeIcons.strokeRoundedDelete02,
                label: 'Delete',
                onTap: () {
                  Navigator.pop(sheetContext);
                  onDelete?.call();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _report(BuildContext context) async {
    final confirmed = await neuConfirmDialog(
      context,
      icon: HugeIcons.strokeRoundedFlag02,
      title: 'Report comment?',
      message:
          'Flag this comment for review. '
          '${comment.authorUsername} is not told who reported it.',
      confirmLabel: 'Report',
    );

    if (confirmed != true) return;
    // There is no reports endpoint on the API yet, so this is as far as it
    // goes — say so rather than claiming the report was filed.
    if (!context.mounted) return;
    showNeuSnack(
      context,
      "Reporting isn't switched on yet",
      tone: NeuSnackTone.info,
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '${months[date.month - 1]} ${date.day}, $hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => _openProfile(context),
                  child: AvatarImage(url: comment.authorAvatarUrl, radius: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          comment.authorUsername,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatDate(comment.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Top right on every comment; what the sheet offers depends on
                // whose comment it is.
                SizedBox(
                  width: 28,
                  height: 28,
                  child: IconButton(
                    onPressed: () => _showActions(context),
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedMoreHorizontal,
                      size: 18,
                      color: Colors.grey.shade500,
                      strokeWidth: 1.8,
                    ),
                    tooltip: 'Comment options',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            CommentText(
              comment.content,
              style: GoogleFonts.poppins(fontSize: 14, height: 1.35),
            ),
            if (onReply != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: onReply,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Reply',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _kBrandBlue,
                      ),
                    ),
                  ),
                ),
              ),
            ],

            // Bottom right: the arrow into the discussion, with the thread's
            // size beside it when there is one.
            if (showChevron) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (comment.replyCount > 0)
                    Text(
                      comment.replyCount == 1
                          ? '1 reply'
                          : '${comment.replyCount} replies',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _kBrandBlue,
                      ),
                    ),
                  const Spacer(),
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    size: 18,
                    strokeWidth: 1.8,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// action sheet row in modal
class ActionSheetRow extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;

  /// Tints icon and label — used to mark the destructive action.
  final Color? color;
  final VoidCallback onTap;

  const ActionSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            HugeIcon(
              icon: icon,
              size: 22,
              color: color ?? Colors.black,
              strokeWidth: 1.8,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: color ?? Colors.black87,
                    ),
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
