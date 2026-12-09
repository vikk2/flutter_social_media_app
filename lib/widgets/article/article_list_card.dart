import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/article.dart';
import 'package:kaifinn_mobile/widgets/article/article_thumbnail.dart';

const Color _kBrandBlue = Color(0xFF00003C);

const List<String> _months = [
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

String formatArticleDate(DateTime date) =>
    '${_months[date.month - 1]} ${date.day}';

String formatCount(int n) =>
    n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';

/// One article in a list: artwork on the left, then title, author and the two
/// tallies the API carries.
///
/// Shared by the articles screen and its search, so a result looks like the row
/// it was found among rather than a second, thinner idea of an article.
class ArticleListCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;

  const ArticleListCard({
    required this.article,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: onTap,
        // transparent: the list already sits on the pale end of the gradient
        child: SizedBox(
          height: 116,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 116,
                  // `contain` shows the whole cover rather than cropping it to
                  // the square, and a landscape one then leaves bands above and
                  // below. kNeuSurface is the page's own colour, so the bands
                  // read as the gap they are — any lighter grey reads as white
                  // space the tile failed to fill.
                  child: ColoredBox(
                    color: kNeuSurface,
                    child: ArticleThumbnail(
                      url: article.thumbnailUrl,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        article.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'By ${article.authorUsername}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: kTextMuted,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Text(
                            formatArticleDate(article.createdAt),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: kTextFaint,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.visibility_outlined,
                            size: 14,
                            color: kTextFaint,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            formatCount(article.viewCount),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: kTextFaint,
                            ),
                          ),
                          const Spacer(),
                          const HugeIcon(
                            icon: HugeIcons.strokeRoundedStar,
                            size: 15,
                            strokeWidth: 2,
                            color: _kBrandBlue,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${article.likeCount}',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _kBrandBlue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
