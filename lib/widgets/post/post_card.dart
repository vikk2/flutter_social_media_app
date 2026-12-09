import 'dart:math' as math;

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/feed_tag.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';
import 'package:kaifinn_mobile/config/media.dart';
import 'package:kaifinn_mobile/screens/posts/media_viewer_screen.dart';
import 'package:kaifinn_mobile/widgets/post/link_preview_card.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:kaifinn_mobile/widgets/post/video_thumbnail.dart';
import 'package:kaifinn_mobile/screens/posts/post_detail_screen.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/services/likes_service.dart';
import 'package:kaifinn_mobile/services/share_service.dart';
import 'package:kaifinn_mobile/widgets/common/count_roll.dart';
import 'package:kaifinn_mobile/widgets/post/share_actions.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/post/heart_icon.dart';
import 'package:kaifinn_mobile/widgets/post/post_actions.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';
import 'package:kaifinn_mobile/models/post.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// Symmetric top and bottom, so an icon's glyph sits at the centre of its own
/// box. A [Row] centres the boxes, not what's drawn in them — lopsided padding
/// here pushes the glyph off-centre and its count no longer lines up with it.
///
/// Nothing on the left: the first glyph starts flush with the card's text
/// column above it.
const EdgeInsets _kActionPadding = EdgeInsets.fromLTRB(0, 6, 6, 6);

/// Between one action and the next, against the 6 between an icon and its own
/// count — the outer gap has to beat the inner one or the counts read as
/// belonging to the wrong icon.
const double _kActionGap = 20;

final TextStyle _kActionCountStyle = GoogleFonts.poppins(
  fontSize: 14,
  fontWeight: FontWeight.w500,
);

class PostCard extends StatefulWidget {
  final Post post;

  // menua action ...
  final bool showActions;

  final VoidCallback? onDeleted;
  // Cut long posts down to a few lines with a See more toggle. Off by default
  // so the detail screen, which has the room, still shows everything.
  final bool clamp;

  /// The ⋯ beside the author. Off where the row above the card already carries
  /// one — a shared post has a single menu, and it belongs to the share.
  final bool showMenu;

  /// Drop the card and read as one continuous column instead.
  ///
  /// A card says "this is a separate object": it floats, it has corners, and
  /// the tinted page shows through the gap on all four sides. That suits the
  /// profile, where posts are a grid of things somebody made. It fights a feed,
  /// where the point is that one post runs into the next — so the feed turns
  /// this on and separates its posts with a hairline instead of a gap.
  ///
  /// Off by default: the profile and the detail screen both want the card.
  final bool threaded;

  const PostCard({
    required this.post,
    this.showActions = true,
    this.onDeleted,
    this.clamp = false,
    this.showMenu = true,
    this.threaded = false,
    super.key,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late bool isLiked;
  late int likeCount;
  bool isLikeLoading = false;
  bool isFollowLoading = false;

  int? _currentUserId;

  late bool _wasFollowingAuthor;

  @override
  void initState() {
    super.initState();
    isLiked = widget.post.isLiked;
    likeCount = widget.post.likeCount;
    _loadCurrentUser();
    // A card built after the change (scrolled into view, or a fresh feed
    // holding a stale payload) takes the store's answer over its own.
    final stored = FollowStore.get(widget.post.userId);
    if (stored != null) widget.post.isFollowingAuthor = stored;
    _wasFollowingAuthor = widget.post.isFollowingAuthor;
    FollowStore.version.addListener(_onFollowChanged);
  }

  @override
  void didUpdateWidget(PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A refetch hands this card a new Post; following someone mutates the one
    // it already holds. Only the first is a new load, and only it re-reads the
    // answer the button's visibility hangs on.
    if (!identical(widget.post, oldWidget.post)) {
      _wasFollowingAuthor = widget.post.isFollowingAuthor;
    }
  }

  @override
  void dispose() {
    FollowStore.version.removeListener(_onFollowChanged);
    super.dispose();
  }

  /// Someone followed this author somewhere else — another card, or their
  /// profile. Rebuild so this card's button agrees.
  void _onFollowChanged() {
    if (!mounted) return;
    final stored = FollowStore.get(widget.post.userId);
    if (stored == null || stored == widget.post.isFollowingAuthor) return;
    setState(() => widget.post.isFollowingAuthor = stored);
  }

  /// [UserAvatar.currentUser] caches the request, so a feed of cards all asking
  /// at once still only fetches the profile a single time.
  Future<void> _loadCurrentUser() async {
    try {
      final user = await UserAvatar.currentUser();
      if (!mounted) return;
      setState(() => _currentUserId = user.id);
    } catch (_) {}
  }

  /// A post can be pictures alone, so the body is not always there to draw.
  bool get _hasContent => widget.post.content.trim().isNotEmpty;

  /// Someone else's post, once we know who is signed in. Null means the
  /// profile lookup is still in flight — the follow pill stays away rather
  /// than appearing on your own post for a frame.
  bool get _canFollow =>
      _currentUserId != null &&
      widget.post.userId != _currentUserId &&
      !_wasFollowingAuthor;

  /// Optimistic, like the heart: flip now and roll back if the request fails.
  Future<void> _toggleFollow() async {
    if (isFollowLoading) return;

    final previous = widget.post.isFollowingAuthor;

    setState(() {
      widget.post.isFollowingAuthor = !previous;
      isFollowLoading = true;
    });
    // Publish straight away so the author's other cards flip with this one.
    FollowStore.set(widget.post.userId, !previous);

    try {
      final following = await FollowService().toggleFollow(widget.post.userId);
      if (!mounted) return;
      // The server decides where we landed, not the optimistic guess.
      setState(() => widget.post.isFollowingAuthor = following);
      FollowStore.set(widget.post.userId, following);
    } catch (e) {
      if (!mounted) return;
      setState(() => widget.post.isFollowingAuthor = previous);
      FollowStore.set(widget.post.userId, previous);
      showNeuSnack(
        context,
        'Failed to update follow',
        tone: NeuSnackTone.error,
      );
    } finally {
      if (mounted) setState(() => isFollowLoading = false);
    }
  }

  /// The card's ⋯ menu, the same one the detail screen's app bar opens.
  void _showActions() {
    showPostActions(
      context,
      post: widget.post,
      currentUserId: _currentUserId,
      // The feed drops the card rather than popping a route — this card is not
      // a screen of its own.
      onDeleted: () {
        if (mounted) widget.onDeleted?.call();
      },
      onEdited: () {
        if (mounted) setState(() {});
      },
    );
  }

  // Wraps a piece of the header so it opens the author's profile.
  Widget _profileTap(Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openAuthorProfile(context),
      child: child,
    );
  }

  void _openAuthorProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(userId: widget.post.userId),
      ),
    );
  }

  // Open the detail screen, then refresh so any like/comment changes show.
  Future<void> _openDetail() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PostDetailScreen(post: widget.post),
      ),
    );
    if (!mounted) return;
    if (result == 'deleted') {
      widget.onDeleted?.call();
      return;
    }
    setState(() {
      isLiked = widget.post.isLiked;
      likeCount = widget.post.likeCount;
    });
  }

  Future<void> _sharePost() async {
    await showShareActions(
      context,
      post: widget.post,
      sharedToProfile: ShareStore.get(widget.post.id) ?? false,
    );
    if (!mounted) return;
    setState(() {}); // the sheet wrote the new count onto the post
  }

  // Keep the shared Post model in sync so other screens (e.g. detail) see it.
  void _syncToPost() {
    widget.post.isLiked = isLiked;
    widget.post.likeCount = likeCount;
  }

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
      setState(() {
        isLiked = result['liked'];
        likeCount = result['like_count'];
      });
      _syncToPost();
    } catch (e) {
      // Roll back the optimistic update.
      setState(() {
        isLiked = previousLiked;
        likeCount = previousCount;
      });
      _syncToPost();
    } finally {
      setState(() {
        isLikeLoading = false;
      });
    }
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 7) return '${date.day}/${date.month}/${date.year}';
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return GestureDetector(
      // open post detail anything ដែលមិនមាន listening, ក្រៅពី author name, avatar, follow button,...
      onTap: widget.showActions ? _openDetail : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        // Threaded posts touch: no gap to sit in, and no horizontal inset
        // either, so the run of them reads as one sheet rather than a stack of
        // tiles. The 16 that was margin becomes padding below, which keeps the
        // text exactly where it was on screen while the white goes edge to edge.
        margin: widget.threaded
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ), // gap between postcard
        // The action row carries 6 of its own padding under the icons, so the
        // card gives back the same amount below it — otherwise the two stack
        // and the row floats well clear of the card's edge.
        padding: EdgeInsets.fromLTRB(
          widget.threaded ? 16 : 14,
          14,
          widget.threaded ? 16 : 14,
          widget.showActions ? 8 : 14,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          // A corner needs something to be a corner against. With the posts
          // flush there is no gap for one to show in, and the shadow would only
          // smudge the hairline the feed draws between them.
          borderRadius: widget.threaded
              ? BorderRadius.zero
              : BorderRadius.circular(16),
          boxShadow: widget.threaded
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Follow and ⋯ ride the username's line, with the timestamp tucked
            // under it. Each piece of the author gets its own tap target rather
            // than one wrapping the lot: a detector around the whole row would
            // race the two buttons now sitting inside it.
            Row(
              children: [
                _profileTap(AvatarImage(url: post.authorAvatarUrl, radius: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _profileTap(
                              Text(
                                post.authorUsername,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          // Not gated on showActions like the two below it: the
                          // detail screen turns those off because its app bar and
                          // action bar already carry them, but it offers no way
                          // to follow the author at all.
                          if (_canFollow) ...[
                            _FollowButton(
                              following: widget.post.isFollowingAuthor,
                              followsYou: widget.post.authorFollowsYou,
                              onTap: _toggleFollow,
                            ),
                            const SizedBox(width: 2),
                          ],
                          // Off on the detail screen, where its app bar already
                          // carries the same menu, and on the Shares tab, where
                          // the share row above the card carries it.
                          if (widget.showActions && widget.showMenu)
                            _ActionButton(
                              hugeIcon: HugeIcons.strokeRoundedMoreHorizontal,
                              color: Colors.grey.shade500,
                              strokeWidth: 1.8,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              onTap: _showActions,
                            ),
                        ],
                      ),
                      _profileTap(
                        Text(
                          _timeAgo(post.createdAt),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // text content — left out entirely when there is none. An empty
            // Text.rich still lays out one blank line, which on an image-only
            // post left a whole line's worth of nothing under the header.
            if (_hasContent) ...[
              const SizedBox(height: 10),
              _PostContent(content: post.content, clamp: widget.clamp),
            ],

            // image
            if (post.images.isNotEmpty) ...[
              // A little more air when the image follows the header directly:
              // the header is a denser block than a line of text, so the same
              // 10 that sits well under a paragraph reads as cramped there.
              SizedBox(height: _hasContent ? 10 : 14),
              _PostImages(
                images: post.images,
                limit: widget.clamp ? 4 : null,
                onSeeMore: _openDetail,
                authorUserId: post.userId,
                authorUsername: post.authorUsername,
                authorAvatarUrl: post.authorAvatarUrl,
                caption: post.content,
              ),
            ],
            if (post.link != null) ...[
              const SizedBox(height: 10),
              LinkPreviewCard(
                link: post.link!,
                // the post's own media already leads; the card steps back
                compact: post.images.isNotEmpty,
              ),
            ],
            if (widget.showActions) ...[
              // 8 here plus the icons' own 6 of top padding reads as 14 — a
              // little more than the 10 above the image, so the controls sit
              // clear of the post rather than against it.
              const SizedBox(height: 8),
              Row(
                children: [
                  // Same heart either way — filled and red once liked.
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _toggleLike,
                    child: Padding(
                      padding: _kActionPadding,
                      child: HeartIcon(
                        filled: isLiked,
                        color: isLiked ? Colors.red : Colors.black,
                      ),
                    ),
                  ),
                  CountRoll(
                    value: likeCount,
                    // the tally follows the heart: a red icon beside a black
                    // number reads as two separate things
                    style: isLiked
                        ? _kActionCountStyle.copyWith(color: Colors.red)
                        : _kActionCountStyle,
                  ),
                  const SizedBox(width: _kActionGap),
                  _ActionButton(
                    hugeIcon: HugeIcons.strokeRoundedMessage02,
                    color: Colors.black,
                    strokeWidth: 1.8,
                    padding: _kActionPadding,
                    onTap: _openDetail,
                  ),
                  CountRoll(
                    value: post.commentCount,
                    style: _kActionCountStyle,
                  ),
                  const SizedBox(width: _kActionGap),
                  _ActionButton(
                    hugeIcon: HugeIcons.strokeRoundedShare04,
                    color: Colors.black,
                    strokeWidth: 1.8,
                    padding: _kActionPadding,
                    onTap: _sharePost,
                  ),
                  if (post.shareCount > 0)
                    CountRoll(
                      value: post.shareCount,
                      style: _kActionCountStyle,
                    ),
                  // The arrow that used to sit here is gone — tapping the card
                  // itself is what opens the post now.
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// follow
class _FollowButton extends StatelessWidget {
  /// Followed already — the label becomes a statement rather than an offer,
  /// and drops to grey: it is the state you are in, not the thing to do next.
  final bool following;

  /// They follow you — the reason to follow back, and what the label says while
  /// you haven't yet.
  final bool followsYou;

  final VoidCallback onTap;

  const _FollowButton({
    required this.following,
    required this.followsYou,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = following ? Colors.grey.shade500 : _kBrandBlue;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      // Widened rather than padded all round: it shares a line with the
      // author's name, so vertical padding would push the timestamp below it
      // further down.
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The plus only makes sense as an offer; once followed it goes.
            if (!following) ...[
              const HugeIcon(
                icon: HugeIcons.strokeRoundedAdd01,
                size: 15,
                color: _kBrandBlue,
                strokeWidth: 2.2,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              following
                  ? 'Following'
                  : followsYou
                  ? 'Follow back'
                  : 'Follow',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A post's attachments.
///
/// A lone image is a left-aligned square exactly the size of a grid tile, so a
/// one-image post and a many-image post share the same rhythm.
///
/// With [limit] set, only that many tiles are drawn and the last one carries a
/// "+N" scrim so the card stays a preview instead of a wall of images; tapping
/// it runs [onSeeMore].
class _PostImages extends StatelessWidget {
  final List<String> images;
  final int? limit;
  final VoidCallback? onSeeMore;

  static const double _spacing = 8;

  /// Carried through only so the full-screen player can say whose clip it is
  /// and what they wrote — the grid itself has no use for them.
  final int? authorUserId;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final String? caption;

  const _PostImages({
    required this.images,
    this.limit,
    this.onSeeMore,
    this.authorUserId,
    this.authorUsername,
    this.authorAvatarUrl,
    this.caption,
  });

  void _openViewer(BuildContext context, int index) {
    // Everything on the post, images and clips in one run, opened at the one
    // tapped: the viewer handles both kinds, so nothing is filtered out and no
    // index has to be rebased onto a shorter list.
    Navigator.push(
      context,
      MaterialPageRoute(
        // Every attachment, not just the ones this card shows, so swiping past
        // a clamped grid's fourth tile still works.
        builder: (context) => MediaViewerScreen(
          urls: images,
          initialIndex: index,
          authorUserId: authorUserId,
          authorUsername: authorUsername,
          authorAvatarUrl: authorAvatarUrl,
          caption: caption,
        ),
      ),
    );
  }

  /// Wraps [Image.network] so a slow or broken image keeps the tile's shape
  /// instead of leaving a blank hole the layout has already reserved space for.
  Widget _tile(BuildContext context, int index) {
    if (isVideoUrl(images[index])) return _videoTile(context, index);

    return GestureDetector(
      onTap: () => _openViewer(context, index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          images[index],
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return _placeholder(
              const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          },
          errorBuilder: (context, error, stack) => _placeholder(
            HugeIcon(icon: HugeIcons.strokeRoundedImage01, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  /// A clip's tile: its own first frame, since the API stores no poster image.
  /// Tapping opens the player.
  Widget _videoTile(BuildContext context, int index) {
    return GestureDetector(
      onTap: () => _openViewer(context, index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: VideoThumbnail.network(images[index], autoplay: true),
      ),
    );
  }

  Widget _placeholder(Widget child) => ColoredBox(
    color: Colors.grey.shade100,
    child: Center(child: child),
  );

  /// Counts the images the grid leaves out, so the last tile can say how many
  /// more there are.
  Widget _moreScrim(int hidden) {
    return Positioned.fill(
      child: GestureDetector(
        onTap: onSeeMore,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: Colors.black.withValues(alpha: 0.45),
            child: Center(
              child: Text(
                '+$hidden',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (images.length == 1) {
      // Measured rather than a width fraction, so the square lands on exactly
      // the same size the 2-column grid gives its tiles.
      return LayoutBuilder(
        builder: (context, constraints) {
          final tileSize = (constraints.maxWidth - _spacing) / 2;
          return Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: tileSize,
              height: tileSize,
              child: _tile(context, 0),
            ),
          );
        },
      );
    }

    final shown = limit == null
        ? images.length
        : math.min(limit!, images.length);
    final hidden = images.length - shown;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: shown,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: _spacing,
        mainAxisSpacing: _spacing,
        childAspectRatio: 1,
      ),
      itemBuilder: (context, index) {
        final tile = _tile(context, index);
        if (hidden == 0 || index != shown - 1) return tile;

        return Stack(
          children: [
            Positioned.fill(child: tile),
            _moreScrim(hidden),
          ],
        );
      },
    );
  }
}

/// Post text, optionally clamped to [_maxLines] with a See more / See less
/// toggle. The toggle only appears when the text really is too long, so short
/// posts are left alone.
class _PostContent extends StatefulWidget {
  final String content;
  final bool clamp;

  const _PostContent({required this.content, required this.clamp});

  @override
  State<_PostContent> createState() => _PostContentState();
}

class _PostContentState extends State<_PostContent> {
  static const int _maxLines = 4;

  bool _expanded = false;

  /// One pass for both, exactly as the web's PostText does it: scanning
  /// separately would pull the #fragment out of a URL and link it as a tag.
  ///
  /// A tag needs at least one letter, so "#1" and a lone "#" stay plain, and
  /// it is unicode-aware (with \p{M} for combining marks) so Khmer tags match.
  static final RegExp _token = RegExp(
    r"""(?<url>https?://[^\s<>"']+)|#(?=[\p{L}\p{M}\p{N}_]*\p{L})(?<tag>[\p{L}\p{M}\p{N}_]+)|@(?<mention>[a-zA-Z0-9_.]+)""",
    unicode: true,
  );

  /// A link at the end of a sentence collects the full stop; it belongs to the
  /// prose, not the address.
  static final RegExp _trailing = RegExp(r'[.,;:!?)\]}]+$');

  /// Held so they can be disposed: a recognizer left behind leaks the gesture
  /// arena entry it registered.
  final List<TapGestureRecognizer> _recognizers = [];

  /// Resolved @names, so a mention can open the right profile. Null means
  /// "looked up and not a user" — the text stays tinted but inert.
  final Map<String, int?> _mentionIds = {};

  @override
  void initState() {
    super.initState();
    _resolveMentions();
  }

  /// After the first frame, not during it: the text shows immediately and the
  /// names become tappable a moment later, rather than the post waiting on a
  /// lookup it may not even need.
  Future<void> _resolveMentions() async {
    final names = _token
        .allMatches(widget.content)
        .map((m) => m.namedGroup('mention'))
        .whereType<String>()
        .toSet();

    for (final name in names) {
      final id = await UserService().getUserIdByUsername(name);
      if (!mounted) return;
      setState(() => _mentionIds[name.toLowerCase()] = id);
    }
  }

  void _openMention(String username) {
    final id = _mentionIds[username.toLowerCase()];
    if (id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(userId: id)),
    );
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  /// Filters the feed by the tag and goes there — the same thing the web does
  /// when a hashtag is clicked. Pops back to the shell first, since this card
  /// may be sitting on the detail screen or a profile.
  void _openTag(String tag) {
    FeedTagStore.set(tag);
    HomeScreen.tab.value = HomeScreen.homeTab;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Splits the content so hashtags are tinted and links are tinted AND
  /// tappable.
  TextSpan _spans(TextStyle style) {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();

    final children = <TextSpan>[];
    var cursor = 0;

    for (final match in _token.allMatches(widget.content)) {
      if (match.start > cursor) {
        children.add(
          TextSpan(text: widget.content.substring(cursor, match.start)),
        );
      }

      final url = match.namedGroup('url');
      if (url != null) {
        final trimmed = url.replaceAll(_trailing, '');
        final recognizer = TapGestureRecognizer()
          ..onTap = () => _openUrl(trimmed);
        _recognizers.add(recognizer);

        children.add(
          TextSpan(
            text: trimmed,
            style: const TextStyle(
              color: _kBrandBlue,
              fontWeight: FontWeight.w500,
            ),
            recognizer: recognizer,
          ),
        );
        // whatever was trimmed goes back as prose
        if (trimmed.length < url.length) {
          children.add(TextSpan(text: url.substring(trimmed.length)));
        }
      } else if (match.namedGroup('mention') != null) {
        final name = match.namedGroup('mention')!;
        final id = _mentionIds[name.toLowerCase()];

        // a name that resolves is tappable; one that does not stays tinted
        // text, since a dead link is worse than none
        TapGestureRecognizer? recognizer;
        if (id != null) {
          recognizer = TapGestureRecognizer()..onTap = () => _openMention(name);
          _recognizers.add(recognizer);
        }

        children.add(
          TextSpan(
            text: match[0],
            style: const TextStyle(
              color: _kBrandBlue,
              fontWeight: FontWeight.w500,
            ),
            recognizer: recognizer,
          ),
        );
      } else {
        final tag = match.namedGroup('tag')!;
        final recognizer = TapGestureRecognizer()..onTap = () => _openTag(tag);
        _recognizers.add(recognizer);

        children.add(
          TextSpan(
            text: match[0],
            style: const TextStyle(
              color: _kBrandBlue,
              fontWeight: FontWeight.w500,
            ),
            recognizer: recognizer,
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < widget.content.length) {
      children.add(TextSpan(text: widget.content.substring(cursor)));
    }

    return TextSpan(style: style, children: children);
  }

  @override
  Widget build(BuildContext context) {
    // 16 is the Material bodyLarge / common feed body size
    final style = GoogleFonts.poppins(fontSize: 16, height: 1.4);
    final span = _spans(style);

    if (!widget.clamp) {
      return Text.rich(span);
    }

    // LayoutBuilder so the measurement redoes itself when the card's width
    // changes (rotation, split screen) and the text re-wraps.
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: span,
          maxLines: _maxLines,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              span,
              maxLines: _expanded ? null : _maxLines,
              overflow: _expanded ? TextOverflow.clip : TextOverflow.ellipsis,
            ),
            if (overflows)
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _expanded ? 'See less' : 'See more',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade600,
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

/// The heart, outlined or solid, from a single asset.
///
/// heart-outline.svg strokes a closed path with `fill="none"`, so flipping that
/// one attribute fills the same shape — no second file to keep in sync.
class _ActionButton extends StatelessWidget {
  final IconData? icon;
  final String? svgAsset;
  final List<List<dynamic>>? hugeIcon;
  final Color color;
  final double strokeWidth;
  final EdgeInsetsGeometry padding;
  final VoidCallback onTap;

  const _ActionButton({
    this.icon,
    this.svgAsset,
    this.hugeIcon,
    required this.color,
    this.strokeWidth = 2.0,
    this.padding = const EdgeInsets.all(8),
    required this.onTap,
  }) : assert(
         icon != null || svgAsset != null || hugeIcon != null,
         'Provide an icon, svgAsset, or hugeIcon',
       );

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (hugeIcon != null) {
      child = HugeIcon(
        icon: hugeIcon!,
        size: 22,
        color: color,
        strokeWidth: strokeWidth,
      );
    } else if (svgAsset != null) {
      child = SvgPicture.asset(
        svgAsset!,
        width: 22,
        height: 22,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    } else {
      child = Icon(icon, size: 22, color: color);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    );
  }
}
