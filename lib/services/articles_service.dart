import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaifinn_mobile/models/article.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import '../config/api_config.dart';

class ArticlesService {
  Future<List<Article>> getArticles() async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/articles'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final List<dynamic> articlesJson = data['data']?['articles'] ?? [];
      return articlesJson.map((json) => Article.fromJson(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load articles');
    }
  }

  /// Reading an article counts as a view — the server bumps it on this call,
  /// so the number that comes back already includes you.
  Future<ArticleDetail> getArticleById(int id) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/articles/$id'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return ArticleDetail.fromJson(data['data']['article']);
    } else {
      throw ApiClient.errorFrom(data, 'Article not found');
    }
  }

  /// Likes the article if it isn't liked, removes it if it is. The count comes
  /// back from the server rather than being guessed at here, since other people
  /// may have liked it since the screen loaded.
  Future<({bool liked, int likeCount})> toggleLike(int articleId) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/articles/$articleId/like'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return (
        liked: data['data']['liked'] as bool,
        likeCount: data['data']['like_count'] as int,
      );
    } else {
      throw ApiClient.errorFrom(data, 'Failed to like article');
    }
  }

  Future<List<ArticleComment>> getComments(int articleId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/articles/$articleId/comments'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final List<dynamic> commentsJson = data['data']?['comments'] ?? [];
      return commentsJson.map((json) => ArticleComment.fromJson(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load comments');
    }
  }

  /// Returns the whole row, author included, so the list can take it as-is
  /// instead of refetching.
  Future<ArticleComment> createComment(
    int articleId,
    String content, {
    int? parentId,
  }) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/articles/$articleId/comments'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'content': content, 'parent_id': parentId}),
    );
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return ArticleComment.fromJson(data['data']['comment']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to post comment');
    }
  }

  /// The id here is the comment's, not the article's. Only the author can
  /// delete it; anyone else gets an error from the server.
  Future<void> deleteComment(int commentId) async {
    final token = await AuthService().getToken();

    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/article-comments/$commentId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(
        ApiClient.decode(response),
        'Failed to delete comment',
      );
    }
  }
}
