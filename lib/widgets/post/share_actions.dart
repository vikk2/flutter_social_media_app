import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart'
    show ActionSheetRow, neuConfirmDialog;
import 'package:kaifinn_mobile/services/share_service.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';

/// The share menu, shared by the feed card and the detail screen's action bar.
///
/// Three ways out of the app, in the order they're reached for: onto your own
/// profile, onto the clipboard, then out to whatever else the phone offers.
///
/// [sharedToProfile] decides whether the first row offers to share or to undo.
/// Returns true if anything happened, so the caller knows to refresh its count.
Future<bool> showShareActions(
  BuildContext context, {
  required Post post,
  required bool sharedToProfile,
}) async {
  final changed = await showModalBottomSheet<bool>(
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
          ActionSheetRow(
            icon: sharedToProfile
                ? HugeIcons.strokeRoundedArrowTurnBackward
                : HugeIcons.strokeRoundedRepeat,
            label: sharedToProfile
                ? 'Remove from your profile'
                : 'Share to your profile',
            onTap: () => Navigator.pop(sheetContext, true),
          ),
          ActionSheetRow(
            icon: HugeIcons.strokeRoundedLink02,
            label: 'Copy link',
            onTap: () => Navigator.pop(sheetContext, false),
          ),
          ActionSheetRow(
            icon: HugeIcons.strokeRoundedShare04,
            label: 'Share via…',
            onTap: () => Navigator.pop(sheetContext, null),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  // The sheet is closed by the time any of this runs, so its own context is
  // gone — everything below works off the caller's.
  if (!context.mounted) return false;

  switch (changed) {
    case true:
      return _toggleProfileShare(
        context,
        post: post,
        sharedToProfile: sharedToProfile,
      );
    case false:
      final outcome = await ShareService.copyLink(post.id);
      // the copy succeeded even when the logging call didn't
      if (outcome != null) post.shareCount = outcome.shareCount;
      if (context.mounted) showNeuSnack(context, 'Link copied');
      return true;
    case null:
      // Dismissing the sheet lands here too, and does nothing — the OS sheet
      // only opens from the row that asked for it.
      return false;
  }
}

/// The app bar's ⋯ on a post reached through someone's Shares tab.
///
/// It's the only menu on that screen, so it carries both actions rather than
/// choosing between them: report, and — on your own share alone — undo. A
/// share you didn't make isn't yours to take back, so that row is simply
/// absent, the same way [showPostActions] hides delete on someone else's post.
Future<void> showSharedByActions(
  BuildContext context, {
  required Post post,
  required SharedBy sharedBy,
  required bool isMine,
  required VoidCallback onUnshared,
}) {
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
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          ActionSheetRow(
            icon: HugeIcons.strokeRoundedFlag02,
            label: 'Report post',
            onTap: () {
              Navigator.pop(sheetContext);
              _reportSharedPost(context, post);
            },
          ),
          // Last, and the only destructive row: nothing below it to fat-finger
          // on the way past.
          if (isMine)
            ActionSheetRow(
              icon: HugeIcons.strokeRoundedDelete02,
              label: 'Undo share',
              color: const Color(0xFFE53935),
              onTap: () {
                Navigator.pop(sheetContext);
                // The sheet's own context goes with it, so the confirm runs
                // against the screen that opened the menu.
                _confirmUnshare(context, sharedBy, onUnshared);
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Future<void> _confirmUnshare(
  BuildContext context,
  SharedBy sharedBy,
  VoidCallback onUnshared,
) async {
  final confirmed = await neuConfirmDialog(
    context,
    icon: HugeIcons.strokeRoundedDelete02,
    title: 'Undo share?',
    message:
        'This post will be removed from your profile. '
        'The post itself stays where it is.',
    confirmLabel: 'Undo share',
  );
  if (confirmed != true) return;

  try {
    final outcome = await ShareService.unshareFromProfile(sharedBy.postId);
    ShareStore.set(sharedBy.postId, outcome.sharedToProfile);
    onUnshared();
  } catch (e) {
    if (context.mounted) {
      showNeuSnack(context, 'Failed to undo share', tone: NeuSnackTone.error);
    }
  }
}

/// Reports the post, not the share — the post is the content, and the same
/// wording [showPostActions] uses is what the reader has seen before.
Future<void> _reportSharedPost(BuildContext context, Post post) async {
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
  // No reports endpoint on the API yet — same as reporting a post.
  if (context.mounted) {
    showNeuSnack(
      context,
      "Reporting isn't switched on yet",
      tone: NeuSnackTone.info,
    );
  }
}

Future<bool> _toggleProfileShare(
  BuildContext context, {
  required Post post,
  required bool sharedToProfile,
}) async {
  try {
    final outcome = sharedToProfile
        ? await ShareService.unshareFromProfile(post.id)
        : await ShareService.shareToProfile(post.id);

    post.shareCount = outcome.shareCount;
    ShareStore.set(post.id, outcome.sharedToProfile);

    if (context.mounted) {
      showNeuSnack(
        context,
        outcome.sharedToProfile
            ? 'Shared to your profile'
            : 'Removed from your profile',
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      showNeuSnack(
        context,
        sharedToProfile ? 'Failed to remove share' : 'Failed to share',
        tone: NeuSnackTone.error,
      );
    }
    return false;
  }
}
