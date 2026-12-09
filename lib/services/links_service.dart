import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaifinn_mobile/models/post.dart';

import '../config/api_config.dart';
import 'auth_services.dart';

/// Reads the page behind a URL, for the card the composer shows before the
/// post exists.
///
/// This has nothing to do with posts: it takes a URL and returns metadata, and
/// nothing is stored until the post is created — at which point the server
/// re-reads the page itself.
class LinksService {
  /// One preview per URL for the life of the app. Failures are NOT cached: a
  /// slow or briefly unreachable host would otherwise be un-previewable until
  /// the app restarted, long after the reason was gone.
  static final Map<String, LinkPreview> _cache = {};

  Future<LinkPreview?> fetchPreview(String url) async {
    final cached = _cache[url];
    if (cached != null) return cached;

    final token = await AuthService().getToken();
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/link-preview',
    ).replace(queryParameters: {'url': url});

    try {
      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body);
      final link = data['data']?['link'];
      if (link == null) return null;

      final preview = LinkPreview.fromJson(link);
      _cache[url] = preview;
      return preview;
    } catch (_) {
      // unreachable page, or no network — the composer just shows no card
      return null;
    }
  }
}
