import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/quote.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:kaifinn_mobile/widgets/common/neu_tabs.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const Color _kBrandBlue = Color(0xFF00003C);

const String _kAll = 'All';

enum _TileKind { feature, wide, small }

class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key});

  @override
  State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  String _topic = _kAll;
  int? _copiedId;

  List<Quote> get _filtered => _topic == _kAll
      ? kQuotes
      : [
          for (final q in kQuotes)
            if (q.topic == _topic) q,
        ];

  Future<void> _copy(Quote quote) async {
    await Clipboard.setData(ClipboardData(text: quote.shareText));
    if (!mounted) return;
    // The label flips in place, and the snack covers the case where the tile
    // has already scrolled out of view.
    setState(() => _copiedId = quote.id);
    showNeuSnack(context, 'Quote copied');
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted && _copiedId == quote.id) setState(() => _copiedId = null);
    });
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
              'Quotes',
              style: GoogleFonts.merriweatherSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          kScreenTopGap,
          16,
          bottomContentGap(context),
        ),
        children: [
          _topicRow(),
          const SizedBox(height: 16),
          ..._bento(_filtered),
        ],
      ),
    );
  }

  /// The filter row, carved into the surface with the selected topic raised
  /// out of it — [NeuTabBar]'s treatment, but scrolling.
  ///
  /// Not NeuTabBar itself: that one gives every tab an equal share of the
  /// width, which is right for two or three and wrong for five, where
  /// "Persistence" would ellipsize away. The groove is the same; only the
  /// track scrolls.
  Widget _topicRow() {
    final topics = [_kAll, ...kQuoteTopics];

    return NeuInset(
      radius: 26,
      depth: 5,
      padding: const EdgeInsets.all(5),
      child: ClipRRect(
        // The groove is painted, not clipped, so without this a pill scrolls
        // out over its own wall. 21 = the outer 26 less the 5 of padding, so
        // the inner curve runs parallel to the outer one.
        borderRadius: BorderRadius.circular(21),
        child: SizedBox(
          // Matches a pill exactly: 9 of padding either side of a 13.5pt line.
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: topics.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, i) => NeuTabPill(
              label: topics[i],
              selected: _topic == topics[i],
              onTap: () => setState(() => _topic = topics[i]),
            ),
          ),
        ),
      ),
    );
  }

  /// The wall, as a bento: one big tile, a pair, one wide, a pair, repeating.
  ///
  /// The phone is too narrow for the web page's four columns, so the rhythm is
  /// rebuilt on two: the feature and the wide tile run full width and differ in
  /// height and type size, and the pairs split the row.
  ///
  /// Driven by position rather than written onto the quotes, so filtering to a
  /// topic re-lays the wall instead of leaving the shape full of holes.
  List<Widget> _bento(List<Quote> quotes) {
    final rows = <Widget>[];
    var i = 0;
    var step = 0; // 0 feature, 1 pair, 2 wide, 3 pair

    while (i < quotes.length) {
      switch (step) {
        case 0:
          rows.add(_tile(quotes[i], _TileKind.feature));
          i++;
        case 2:
          rows.add(_tile(quotes[i], _TileKind.wide));
          i++;
        default:
          // An odd one left over runs full width rather than sitting next to a
          // gap where its partner would have been.
          if (i + 1 < quotes.length) {
            rows.add(
              // Both halves take the height of the taller quote, so the row
              // has a floor instead of two ragged cards.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _tile(quotes[i], _TileKind.small)),
                    const SizedBox(width: 12),
                    Expanded(child: _tile(quotes[i + 1], _TileKind.small)),
                  ],
                ),
              ),
            );
            i += 2;
          } else {
            rows.add(_tile(quotes[i], _TileKind.wide));
            i++;
          }
      }
      step = (step + 1) % 4;
      if (i < quotes.length) rows.add(const SizedBox(height: 12));
    }

    return rows;
  }

  Widget _tile(Quote quote, _TileKind kind) {
    // The feature carries the brand fill, so everything inside it needs the
    // other half of the palette.
    final feature = kind == _TileKind.feature;
    final onBrand = feature ? Colors.white : null;

    final quoteSize = switch (kind) {
      _TileKind.feature => 19.0,
      _TileKind.wide => 16.0,
      _TileKind.small => 13.5,
    };

    return Container(
      constraints: BoxConstraints(minHeight: feature ? 190 : 0),
      padding: EdgeInsets.all(kind == _TileKind.small ? 14 : 18),
      decoration: BoxDecoration(
        color: feature ? _kBrandBlue : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: feature ? 0.14 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        // A small tile is stretched to its partner's height, so its contents
        // have to fill rather than huddle at the top.
        mainAxisSize: MainAxisSize.min,
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedQuoteDown,
            size: kind == _TileKind.small ? 20 : 26,
            strokeWidth: 1.8,
            color: feature
                ? Colors.white.withValues(alpha: 0.45)
                : const Color(0xFFB3C6FF),
          ),
          const SizedBox(height: 10),
          Text(
            quote.text,
            style: GoogleFonts.poppins(
              fontSize: quoteSize,
              fontWeight: FontWeight.w500,
              height: 1.45,
              color: onBrand ?? Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            quote.author,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: onBrand ?? Colors.black87,
            ),
          ),
          if (quote.source != null)
            Text(
              quote.source!,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: feature
                    ? Colors.white.withValues(alpha: 0.65)
                    : kTextFaint,
              ),
            ),
          // Only the paired tiles may push their footer to the floor. They are
          // stretched to their partner's height, so the column is bounded and
          // a flex child is legal; the full-width tiles sit in a ListView with
          // an unbounded height, where a Spacer has nothing to divide up.
          if (kind == _TileKind.small) const Spacer(),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            color: feature
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.grey.shade200,
          ),
          const SizedBox(height: 10),
          _tileFooter(quote, kind),
        ],
      ),
    );
  }

  Widget _tileFooter(Quote quote, _TileKind kind) {
    final feature = kind == _TileKind.feature;
    final copied = _copiedId == quote.id;

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: feature
            ? Colors.white.withValues(alpha: 0.18)
            : const Color(0xFFEEEEF4),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        quote.topic,
        style: GoogleFonts.poppins(
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          color: feature ? Colors.white : _kBrandBlue,
        ),
      ),
    );

    final copyColor = feature
        ? Colors.white.withValues(alpha: 0.8)
        : (copied ? _kBrandBlue : kTextFaint);

    final copy = InkWell(
      onTap: () => _copy(quote),
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HugeIcon(
              icon: copied
                  ? HugeIcons.strokeRoundedTick02
                  : HugeIcons.strokeRoundedCopy01,
              size: 14,
              strokeWidth: 2,
              color: copyColor,
            ),
            const SizedBox(width: 5),
            Text(
              copied ? 'Copied' : 'Copy',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: copyColor,
              ),
            ),
          ],
        ),
      ),
    );

    // A small tile has no room for both side by side once the topic is a word
    // like "Persistence", so there the pill gives way to the action.
    if (kind == _TileKind.small) {
      return Align(alignment: Alignment.centerLeft, child: copy);
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [pill, copy],
    );
  }
}
