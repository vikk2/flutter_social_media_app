import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/article.dart';
import 'package:kaifinn_mobile/widgets/article/article_list_card.dart'
    show formatArticleDate;
import 'package:kaifinn_mobile/services/articles_service.dart';
import 'package:kaifinn_mobile/widgets/article/article_thumbnail.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const Color _kBrandBlue = Color(0xFF00003C);

// The two ends of the Post button's face. Same pair NeuSubmitButton uses: a
// flat fill reads as a plain button however the shadows are set, so the tilt
// across the face is what makes it look moulded.
const Color _kBrandLight = Color(0xFF26264F);
const Color _kBrandDark = Color(0xFF00002A);

/// How tall an image inside the article body is allowed to get. A wide picture
/// still spans the column; a tall one is held to this and centred.
const double _kBodyImageMaxHeight = 260;

class ArticleDetailScreen extends StatefulWidget {
  final int articleId;

  const ArticleDetailScreen({required this.articleId, super.key});

  @override
  State<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends State<ArticleDetailScreen> {
  final TextEditingController _commentController = TextEditingController();

  ArticleDetail? article;
  // null while in flight; an empty list is a real answer
  List<ArticleComment>? comments;
  int? myUserId;
  bool isLoading = true;
  bool isPosting = false;
  // a second tap while the first is in flight would race the server's answer
  bool isLiking = false;

  @override
  void initState() {
    super.initState();
    _loadArticle();
    _loadViewer();
  }

  /// Who is reading, so a comment of your own can offer a delete. Failing to
  /// know is harmless — no delete buttons appear.
  Future<void> _loadViewer() async {
    try {
      final user = await UserAvatar.currentUser();
      if (!mounted) return;
      setState(() => myUserId = user.id);
    } catch (_) {}
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadArticle() async {
    try {
      final result = await ArticlesService().getArticleById(widget.articleId);
      if (!mounted) return;
      setState(() {
        article = result;
        isLoading = false;
      });
      _loadComments();
    } catch (_) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  /// Their own request, so a slow comment list does not hold up the article.
  Future<void> _loadComments() async {
    try {
      final result = await ArticlesService().getComments(widget.articleId);
      if (!mounted) return;
      setState(() => comments = result);
    } catch (_) {
      if (!mounted) return;
      setState(() => comments = []);
    }
  }

  /// Optimistic: the star flips now and rolls back if the request fails. The
  /// count the server returns wins, since other people may have liked it since
  /// the screen loaded.
  Future<void> _toggleLike() async {
    final current = article;
    if (current == null || isLiking) return;
    isLiking = true;

    final wasLiked = current.isLiked;
    setState(() {
      current.isLiked = !wasLiked;
      current.likeCount += wasLiked ? -1 : 1;
    });

    try {
      final result = await ArticlesService().toggleLike(current.id);
      if (!mounted) return;
      setState(() {
        current.isLiked = result.liked;
        current.likeCount = result.likeCount;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        current.isLiked = wasLiked;
        current.likeCount += wasLiked ? 1 : -1;
      });
    } finally {
      isLiking = false;
    }
  }

  Future<void> _addComment() async {
    final current = article;
    final text = _commentController.text.trim();
    if (current == null || text.isEmpty || isPosting) return;

    // Same as the post detail composer: the comment lands where the keyboard
    // was covering.
    FocusScope.of(context).unfocus();
    setState(() => isPosting = true);

    try {
      // the server returns the whole row, author included, so nothing here has
      // to guess who wrote it
      final comment = await ArticlesService().createComment(current.id, text);
      if (!mounted) return;
      setState(() {
        comments = [...(comments ?? []), comment];
        current.commentCount++;
        _commentController.clear();
      });
    } catch (_) {
      // the field keeps what you typed, so the retry is one more tap
      if (!mounted) return;
      showNeuSnack(context, 'Could not post your comment');
    } finally {
      if (mounted) setState(() => isPosting = false);
    }
  }

  Future<void> _deleteComment(ArticleComment comment) async {
    final current = article;
    final previous = comments ?? [];

    setState(() {
      comments = previous.where((c) => c.id != comment.id).toList();
      if (current != null) current.commentCount--;
    });

    try {
      await ArticlesService().deleteComment(comment.id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        comments = previous;
        if (current != null) current.commentCount++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = article;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.black,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Article',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : current == null
          ? Center(
              child: Text(
                'Article not found.',
                style: GoogleFonts.poppins(color: Colors.grey),
              ),
            )
          : _body(current),
    );
  }

  Widget _body(ArticleDetail current) {
    final thumbnail = current.thumbnailUrl;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (thumbnail != null && thumbnail.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ArticleThumbnail(url: thumbnail),
          ),
        const SizedBox(height: 16),
        Text(
          current.title,
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${current.authorUsername} · ${formatArticleDate(current.createdAt)}, '
          '${current.createdAt.year}',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500),
        ),
        const SizedBox(height: 16),
        _markdownBody(current.content),
        const SizedBox(height: 18),
        _likeButton(current),
        const SizedBox(height: 18),
        const Divider(height: 1),
        const SizedBox(height: 14),
        Text(
          'Comments',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 10),
        if (comments == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Loading comments…',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade400,
              ),
            ),
          )
        else if (comments!.isEmpty)
          Text(
            'No comments yet.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade400,
            ),
          )
        else
          ...comments!.map(_commentTile),
        const SizedBox(height: 12),
        _commentField(),
      ],
    );
  }

  /// The article's words.
  ///
  /// Markdown, because that is what the web editor writes — this app only
  /// reads. A body written before the editor existed is plain text, which is
  /// valid markdown and renders as the paragraphs it always was, so nothing
  /// had to be migrated.
  Widget _markdownBody(String content) {
    return MarkdownBody(
      data: content,
      selectable: true,
      onTapLink: (text, href, title) {
        if (href != null)
          launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication);
      },
      styleSheet: MarkdownStyleSheet(
        p: GoogleFonts.poppins(fontSize: 15, height: 1.6),
        h1: GoogleFonts.poppins(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        h2: GoogleFonts.poppins(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        h3: GoogleFonts.poppins(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        listBullet: GoogleFonts.poppins(fontSize: 15, height: 1.6),
        a: GoogleFonts.poppins(fontSize: 15, color: _kBrandBlue),
        blockquote: GoogleFonts.poppins(
          fontSize: 15,
          height: 1.6,
          color: kTextMuted,
        ),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: Colors.grey.shade300, width: 3),
          ),
        ),
        blockquotePadding: const EdgeInsets.only(left: 12),
        code: GoogleFonts.robotoMono(
          fontSize: 13,
          backgroundColor: Colors.grey.shade100,
        ),
        codeblockDecoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      sizedImageBuilder: (config) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: ConstrainedBox(
            // Capped rather than full-bleed: an illustration inside the prose
            // is there to support the sentence next to it, and one running the
            // whole width at its natural height pushes the text off the screen.
            constraints: const BoxConstraints(maxHeight: _kBodyImageMaxHeight),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                config.uri.toString(),
                // contain, not cover: the height is a limit now, and cover
                // would crop the sides off to meet it
                fit: BoxFit.contain,
                // a picture that will not load should not leave a gap the
                // reader has to wonder about
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _likeButton(ArticleDetail current) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _toggleLike,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HugeIcon(
              icon: HugeIcons.strokeRoundedStar,
              size: 20,
              strokeWidth: current.isLiked ? 2.4 : 1.8,
              color: current.isLiked
                  ? Colors.amber.shade600
                  : Colors.grey.shade500,
            ),
            const SizedBox(width: 6),
            Text(
              '${current.likeCount}',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: current.isLiked
                    ? Colors.amber.shade700
                    : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _commentTile(ArticleComment comment) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarImage(url: comment.authorAvatarUrl, radius: 14),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    comment.authorUsername,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    comment.content,
                    style: GoogleFonts.poppins(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          // the server enforces this too; the button is only offered on your
          // own comment so it is never shown and then refused
          if (myUserId != null && comment.userId == myUserId)
            IconButton(
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedDelete02,
                size: 16,
                color: Colors.grey.shade400,
              ),
              onPressed: () => _deleteComment(comment),
              tooltip: 'Delete comment',
            ),
        ],
      ),
    );
  }

  Widget _commentField() {
    return Row(
      children: [
        Expanded(
          // Carved in, where the Post button beside it stands proud: the field
          // is the thing you put something into, and the raised treatment is
          // reserved for what you press. Radius matches the button's 14, and
          // the padding lands the well at its 44 so the two sit level.
          child: NeuInset(
            radius: 14,
            depth: 5,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: TextField(
              controller: _commentController,
              cursorColor: _kBrandBlue,
              style: GoogleFonts.poppins(fontSize: 13),
              onSubmitted: (_) => _addComment(),
              decoration: InputDecoration(
                hintText: 'Add a comment...',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey.shade400,
                ),
                // The groove draws the input now — a border or a fill here
                // would sit on top of the shape instead of being it, and the
                // well already supplies the padding.
                border: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _NeuPostButton(loading: isPosting, onTap: _addComment),
      ],
    );
  }
}

/// The composer's Post button, extruded from the screen and pressing into it.
///
/// The press physics are [NeuSubmitButton]'s — gradient tilting across the
/// face, a couple of pixels of travel, the outer shadows collapsing to a seat.
/// It is not that widget because that one is a full-width form control and
/// this one sits in a row beside the field.
class _NeuPostButton extends StatefulWidget {
  final bool loading;
  final VoidCallback onTap;

  const _NeuPostButton({required this.loading, required this.onTap});

  @override
  State<_NeuPostButton> createState() => _NeuPostButtonState();
}

class _NeuPostButtonState extends State<_NeuPostButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    // Pressed and loading are the same picture: both mean the button has
    // already been taken, so neither should still look pressable.
    final down = _pressed || widget.loading;

    return GestureDetector(
      onTapDown: widget.loading ? null : (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.loading ? null : widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        // Both fixed, sized for the longer "Posting…": a button that grew
        // mid-tap would shove the field sideways under your thumb.
        height: 44,
        width: 104,
        alignment: Alignment.center,
        transform: Matrix4.translationValues(0, down ? 2 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: down
                ? const [_kBrandDark, _kBrandLight]
                : const [_kBrandLight, _kBrandDark],
          ),
          boxShadow: down
              ? const [
                  BoxShadow(
                    color: kNeuShadowDeep,
                    offset: Offset(1, 1),
                    blurRadius: 3,
                  ),
                ]
              : neuExtruded(distance: 4, blur: 9),
        ),
        child: Text(
          widget.loading ? 'Posting…' : 'Post',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
