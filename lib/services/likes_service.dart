import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/user.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';

class LikesService {
  /// Who liked a post, newest first. The API caps the list, since this only
  /// feeds the handful of avatars shown on the detail screen.
  Future<List<User>> getLikers(int postId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId/likes'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final likers = data['data']['likers'] as List? ?? [];
      return likers.map((json) => User.fromJSON(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load likes');
    }
  }

  Future<Map<String, dynamic>> toggleLike(int postId) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/posts/$postId/like'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return data['data']; // liked: .., like_count: ..
    } else {
      throw ApiClient.errorFrom(data, 'Failed to toggle like');
    }
  }
}
