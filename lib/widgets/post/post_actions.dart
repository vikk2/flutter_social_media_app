import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart';
import 'package:kaifinn_mobile/screens/posts/edit_post_screen.dart';
import 'package:kaifinn_mobile/services/posts_service.dart';

/// A post's ⋯ menu, shared by the feed card and the detail screen's app bar so
/// the same post offers the same actions wherever it is shown.
///
/// [currentUserId] decides which of delete and report is on offer — while it is
/// still null neither appears, so the wrong one never flashes up during the
/// profile lookup.
///
/// Deleting calls the API here and only runs [onDeleted] once it succeeds; what
/// that means is the caller's, since the feed drops a card where the detail
/// screen pops a route.
///
/// [onEdited] fires after the editor saves, with the post already rewritten in
/// place — callers only need to rebuild.
Future<void> showPostActions(
  BuildContext context, {
  required Post post,
  required int? currentUserId,
  required VoidCallback onDeleted,
  VoidCallback? onEdited,
}) {
  final isMine = post.userId == currentUserId;

  return showModalBottomSheet(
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
          // grab handle, so the sheet reads as draggable
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // No Share here: both places this sheet opens from already carry one
          // — the feed card in its action row, the detail screen in its bottom
          // bar — so a third would just be the same action twice on screen.
          if (currentUserId != null && isMine)
            ActionSheetRow(
              icon: HugeIcons.strokeRoundedEdit02,
              label: 'Edit post',
              onTap: () {
                Navigator.pop(sheetContext);
                _editPost(context, post: post, onEdited: onEdited);
              },
            ),
          if (currentUserId != null)
            isMine
                ? ActionSheetRow(
                    icon: HugeIcons.strokeRoundedDelete02,
                    label: 'Delete post',
                    color: const Color(0xFFE53935),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      // The sheet's own context is gone with it, so the confirm
                      // runs against the screen that opened the menu.
                      _confirmDelete(context, post: post, onDeleted: onDeleted);
                    },
                  )
                : ActionSheetRow(
                    icon: HugeIcons.strokeRoundedFlag02,
                    label: 'Report post',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _reportPost(context, post: post);
                    },
                  ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Opens the editor and writes the saved text back onto the post, so every card
/// holding this instance shows it — the model is shared, not copied per screen.
Future<void> _editPost(
  BuildContext context, {
  required Post post,
  required VoidCallback? onEdited,
}) async {
  final saved = await Navigator.push<String>(
    context,
    MaterialPageRoute(builder: (_) => EditPostScreen(post: post)),
  );

  if (saved == null) return;
  post.content = saved;
  onEdited?.call();
}

Future<void> _reportPost(BuildContext context, {required Post post}) async {
  final confirmed = await neuConfirmDialog(
    context,
    icon: HugeIcons.strokeRoundedFlag02,
    title: 'Report post?',
    message:
        'Flag this post for review. '
        '${post.authorUsername} is not told who reported it.',
    confirmLabel: 'Report',
  );

  if (confirmed != true) return;
  // No reports endpoint on the API yet — same as reporting a comment.
  if (!context.mounted) return;
  showNeuSnack(
    context,
    "Reporting isn't switched on yet",
    tone: NeuSnackTone.info,
  );
}

Future<void> _confirmDelete(
  BuildContext context, {
  required Post post,
  required VoidCallback onDeleted,
}) async {
  // The caller may tear its own context down in [onDeleted], so a failure
  // is reported before that is called and only while the context is alive.
  final confirmed = await neuConfirmDialog(
    context,
    icon: HugeIcons.strokeRoundedDelete02,
    title: 'Delete post?',
    message: 'This post will be permanently deleted and can’t be recovered.',
    confirmLabel: 'Delete',
  );
  if (confirmed != true) return;

  try {
    await PostsService().deletePost(post.id);
    onDeleted();
  } catch (e) {
    if (!context.mounted) return;
    showNeuSnack(context, 'Failed to delete post', tone: NeuSnackTone.error);
  }
}
