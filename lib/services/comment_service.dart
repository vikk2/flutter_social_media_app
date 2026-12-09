import 'dart:convert';

import 'package:kaifinn_mobile/config/api_config.dart';
import 'package:kaifinn_mobile/models/comment.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import 'package:http/http.dart' as http;

class CommentService {
  Future<List<Comment>> getComments(int postId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId/comments'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      List<dynamic> commentsJSON = data['data']?['comments'] ?? [];
      return commentsJSON.map((json) => Comment.fromJSON(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load comments');
    }
  }

  Future<List<Comment>> getReplies(int commentId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/comment/$commentId/replies'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final replies = data['data']['comments'] as List? ?? [];
      return replies.map((json) => Comment.fromJSON(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load replies');
    }
  }

  Future<Comment> createComment(
    int postId,
    String content, {
    int? parentId,
  }) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId/comments'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'content': content, 'parent_id': ?parentId}),
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return Comment.fromJSON(data['data']['comment']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to create comment');
    }
  }

  Future<void> deleteComment(int commentId) async {
    final token = await AuthService().getToken();

    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/comment/$commentId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, 'Failed to delete comment');
    }
  }
}
