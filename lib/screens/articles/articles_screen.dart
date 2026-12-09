import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/article.dart';
import 'package:kaifinn_mobile/screens/articles/article_detail_screen.dart';
import 'package:kaifinn_mobile/screens/articles/article_search_screen.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';
import 'package:kaifinn_mobile/services/articles_service.dart';
import 'package:kaifinn_mobile/widgets/article/article_list_card.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

// Smaller than the shared 20, matching the courses page: these headings sit
// tight to their content, where that size reads as oversized.
const double _kSectionHeadingSize = 16;

class _Category {
  final String name;
  final String image;

  const _Category(this.name, this.image);
}

// Static for now, same as the web page — articles have no category field yet.
const List<_Category> _categories = [
  _Category('Engineering', 'assets/images/articles/categories/category1.jpg'),
  _Category('Design', 'assets/images/articles/categories/category2.jpg'),
  _Category('Backend', 'assets/images/articles/categories/category3.jpg'),
  _Category('Frontend', 'assets/images/articles/categories/category4.jpg'),
  _Category('Database', 'assets/images/articles/categories/category5.jpg'),
  _Category('Career', 'assets/images/articles/categories/category6.jpg'),
];

class ArticlesScreen extends StatefulWidget {
  const ArticlesScreen({super.key});

  @override
  State<ArticlesScreen> createState() => _ArticlesScreenState();
}

class _ArticlesScreenState extends State<ArticlesScreen> {
  List<Article> articles = [];
  bool isLoading = true;

  /// Searching happens on its own screen, the way it does for people, courses
  /// and music — this one only has to hand over the list it is holding.
  void _openSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ArticleSearchScreen(articles: articles),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadArticles();
    HomeScreen.tab.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    HomeScreen.tab.removeListener(_onTabChanged);
    super.dispose();
  }

  /// The tab stays alive in the shell's IndexedStack, so `initState` runs once
  /// for the life of the app and the list it fetched would never catch an
  /// article written from the web afterwards. Landing here asks again.
  void _onTabChanged() {
    if (!mounted || HomeScreen.tab.value != HomeScreen.articlesTab) return;
    _loadArticles(silent: true);
  }

  /// `silent` keeps whatever is already on screen while the request runs —
  /// swapping a list you were reading for a spinner every time you come back
  /// to the tab is worse than a beat of staleness. The first load has nothing
  /// to keep, so it shows the spinner.
  Future<void> _loadArticles({bool silent = false}) async {
    if (!silent) setState(() => isLoading = true);
    try {
      final result = await ArticlesService().getArticles();
      if (!mounted) return;
      setState(() {
        articles = result;
        isLoading = false;
      });
    } catch (_) {
      // an empty list rather than a stuck spinner — the screen has its own
      // empty state and it reads better than a half-loaded one. A refresh that
      // fails keeps the list it already had: there is something to show, and
      // emptying it would turn a failed reload into a worse screen.
      if (!mounted) return;
      setState(() {
        if (!silent) articles = [];
        isLoading = false;
      });
    }
  }

  // most read first; view_count is the only ranking the API carries
  List<Article> get _topArticles {
    final sorted = [...articles]
      ..sort((a, b) => b.viewCount.compareTo(a.viewCount));
    return sorted.take(5).toList();
  }

  void _openArticle(Article article) {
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
      appBar: AppBar(
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            const UserAvatar(radius: 22),
            const SizedBox(width: 10),
            Text(
              'Articles',
              style: GoogleFonts.merriweatherSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedNotification01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            onPressed: () {},
          ),
          IconButton(
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedSearch01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            tooltip: 'Search articles',
            // Nothing to search until the articles are in — the search screen
            // filters the list this one is holding.
            onPressed: articles.isEmpty ? null : _openSearch,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadArticles(silent: true),
              child: ListView(
                // the empty state is shorter than the screen, and without this
                // there is nothing to drag — which is exactly when a refresh is
                // most wanted
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  16,
                  kScreenTopGap,
                  16,
                  bottomContentGap(context),
                ),
                children: [
                  if (articles.isNotEmpty) ...[
                    _categoryList(),
                    const SizedBox(height: 20),
                    _topFive(),
                  ],
                  const SizedBox(height: 20),
                  if (articles.isEmpty)
                    _emptyState()
                  else ...[
                    Text(
                      'Browse all articles',
                      style: sectionHeading(fontSize: _kSectionHeadingSize),
                    ),
                    const SizedBox(height: 10),
                    // a rule between rows, never after the last one — a
                    // trailing divider reads as a list that got cut off
                    for (int i = 0; i < articles.length; i++) ...[
                      ArticleListCard(
                        article: articles[i],
                        onTap: () => _openArticle(articles[i]),
                      ),
                      if (i < articles.length - 1)
                        Padding(
                          // the card carries 12 below itself, so this matches
                          // it above the next one and the rule sits centred
                          padding: const EdgeInsets.only(bottom: 12),
                          // kNeuShadow, not a grey: the page is kNeuSurface
                          // (#ECF0F3) and shade200 (#EEEEEE) is invisible on
                          // it. Same rule post_detail_screen draws.
                          child: const Divider(
                            height: 1,
                            thickness: 1,
                            color: kNeuShadow,
                          ),
                        ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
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
          Text(title, style: sectionHeading(fontSize: _kSectionHeadingSize)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _topFive() {
    return _sectionCard(
      title: 'Top 5 articles',
      child: Column(
        children: [
          for (int i = 0; i < _topArticles.length; i++)
            InkWell(
              onTap: () => _openArticle(_topArticles[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${i + 1}',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade300,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _topArticles[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${_topArticles[i].authorUsername} · '
                            '${formatArticleDate(_topArticles[i].createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: kTextFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Artwork tiles that scroll sideways, the same rail shape the courses page
  /// uses for instructors.
  Widget _categoryList() {
    return _sectionCard(
      title: 'Categories',
      child: SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(top: 4),
          itemCount: _categories.length,
          separatorBuilder: (context, index) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final category = _categories[index];

            return ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 104,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(category.image, fit: BoxFit.cover),
                    // bottom-up scrim so the label reads over any artwork
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops: const [0.0, 0.6, 1.0],
                          colors: [
                            Colors.black.withValues(alpha: 0.80),
                            Colors.black.withValues(alpha: 0.25),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: Text(
                        category.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Colors.grey.shade100,
            child: Icon(Icons.article_outlined, color: Colors.grey.shade400),
          ),
          const SizedBox(height: 12),
          Text(
            'No articles yet',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Check back soon — new articles are on the way.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}
