/// Finding links in what someone typed.
///
/// Deliberately narrow: http(s) only, which is all the API will unfurl, so the
/// composer never offers a preview the server is going to refuse. Mirrors
/// findUrls() in the web app's useLinks.ts — if the two drift, the same text
/// previews differently on each client.
final RegExp _urlPattern = RegExp(
  r'https?://[^\s<>"'
  "'"
  r']+',
  caseSensitive: false,
);

/// A link at the end of a sentence collects the full stop; it belongs to the
/// prose, not the address.
final RegExp _trailing = RegExp(r'[.,;:!?)\]}]+$');

/// Every URL in [text], in the order written, without repeats.
List<String> findUrls(String text) {
  final seen = <String>{};
  for (final match in _urlPattern.allMatches(text)) {
    seen.add(match.group(0)!.replaceAll(_trailing, ''));
  }
  return seen.toList();
}

String? findFirstUrl(String text) {
  final urls = findUrls(text);
  return urls.isEmpty ? null : urls.first;
}
