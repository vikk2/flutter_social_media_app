import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:url_launcher/url_launcher.dart';

/// The card a post shows for the URL in its text.
///
/// Two layouts, matching the web: [compact] is a row with a square thumbnail,
/// used when the post ALSO carries photos or a clip — two big pictures on one
/// card compete, and the author's own media should win. Otherwise the artwork
/// leads.
///
/// [editable] is the composer's copy: a draft, so it gets a remove button
/// instead of opening anything.
class LinkPreviewCard extends StatelessWidget {
  const LinkPreviewCard({
    super.key,
    required this.link,
    this.compact = false,
    this.editable = false,
    this.onRemove,
  });

  final LinkPreview link;
  final bool compact;
  final bool editable;
  final VoidCallback? onRemove;

  Future<void> _open() async {
    final uri = Uri.tryParse(link.url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final heading = (link.title?.trim().isNotEmpty ?? false)
        ? link.title!
        : link.host;

    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: compact ? _compactBody(heading) : _heroBody(heading),
    );

    return Stack(
      children: [
        editable
            ? card
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _open,
                child: card,
              ),

        if (editable)
          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: onRemove,
              child: const CircleAvatar(
                radius: 13,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 15, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  Widget _heroBody(String heading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (link.imageUrl != null)
          // 1.91:1 is the ratio Open Graph images are authored at (1200x630),
          // so cover has almost nothing left to crop
          AspectRatio(
            aspectRatio: 1.91,
            child: Image.network(
              link.imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        Padding(padding: const EdgeInsets.all(12), child: _text(heading)),
      ],
    );
  }

  Widget _compactBody(String heading) {
    // NOT CrossAxisAlignment.stretch: this card sits in a Column inside a
    // sliver, where height is unbounded, and stretch has to know the row's
    // height to size its children. That throws during layout, and a layout
    // that throws inside a sliver takes the rest of the feed with it — the
    // list stops at that post and will not scroll past it.
    return SizedBox(
      height: 84,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (link.imageUrl != null)
            SizedBox(
              width: 84,
              height: 84,
              child: Image.network(
                link.imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Container(color: Colors.grey.shade100),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [_text(heading)],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _text(String heading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          (link.siteName?.trim().isNotEmpty ?? false)
              ? link.siteName!.toUpperCase()
              : link.host.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
            color: Colors.grey.shade500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          heading,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.25,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
