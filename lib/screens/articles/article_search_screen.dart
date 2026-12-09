import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/article.dart';
import 'package:kaifinn_mobile/screens/articles/article_detail_screen.dart';
import 'package:kaifinn_mobile/widgets/article/article_list_card.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// Find an article by title or author.
///
/// Filters the list the articles screen has already loaded rather than asking
/// the API: `/articles` returns the whole set with no query of its own. That
/// also makes this instant, with no debounce or spinner to arrange.
class ArticleSearchScreen extends StatefulWidget {
  /// The articles as the screen behind it has them. Passed in rather than
  /// fetched again: it is the same list, and refetching would only be a slower
  /// way to arrive at what the caller is already holding.
  final List<Article> articles;

  const ArticleSearchScreen({required this.articles, super.key});

  @override
  State<ArticleSearchScreen> createState() => _ArticleSearchScreenState();
}

class _ArticleSearchScreenState extends State<ArticleSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _query => _controller.text.trim().toLowerCase();

  /// Title and author. The body is not on the list payload — it is the largest
  /// column and the list never shows it — so the web search covers the same two.
  List<Article> get _results {
    final query = _query;
    if (query.isEmpty) return const [];

    return widget.articles
        .where(
          (article) =>
              article.title.toLowerCase().contains(query) ||
              article.authorUsername.toLowerCase().contains(query),
        )
        .toList();
  }

  void _openArticle(Article article) {
    _focus.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ArticleDetailScreen(articleId: article.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kNeuSurface,
      appBar: AppBar(
        backgroundColor: kNeuSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            strokeWidth: 1.8,
            color: Colors.black87,
          ),
          tooltip: 'Back',
        ),
        title: _field(),
        // The field is the title, so it keeps the room the actions would take.
        actions: const [SizedBox(width: 16)],
      ),
      body: _body(),
    );
  }

  /// The same carved box the people, course and music searches use, so every
  /// search in the app is recognisably the same thing.
  Widget _field() {
    return NeuInset(
      radius: 22,
      depth: 5,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedSearch01,
            strokeWidth: 1.8,
            size: 18,
            color: kTextFaint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _focus.unfocus(),
              cursorColor: _kBrandBlue,
              style: GoogleFonts.poppins(fontSize: 15, color: Colors.black87),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: 'Title or author',
                hintStyle: GoogleFonts.poppins(fontSize: 15, color: kTextFaint),
              ),
            ),
          ),
          if (_controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _controller.clear();
                _focus.requestFocus();
              },
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.close, size: 18, color: kTextFaint),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_query.isEmpty) {
      return _message(
        'Search articles',
        detail: 'Find an article by its title or who wrote it.',
      );
    }

    final results = _results;
    if (results.isEmpty) {
      return _message(
        'No articles found',
        detail: 'Nothing matching “${_controller.text.trim()}”.',
      );
    }

    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: results.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '${results.length} '
              '${results.length == 1 ? 'result' : 'results'}',
              style: sectionHeading(fontSize: 16),
            ),
          );
        }

        final article = results[index - 1];
        return ArticleListCard(
          article: article,
          onTap: () => _openArticle(article),
        );
      },
    );
  }

  /// The prompt before a search, and the shrug after one that found nothing.
  Widget _message(String title, {required String detail}) {
    return Align(
      alignment: const Alignment(0, -0.4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/image3d.png',
              width: 200,
              // The source runs several thousand pixels wide — decoding it
              // whole to paint 200 costs far more memory than the picture.
              cacheWidth: 600,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
            ),
          ],
        ),
      ),
    );
  }
}
