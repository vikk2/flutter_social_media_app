import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/user.dart';
import 'api_client.dart';
import 'auth_services.dart';

class UserService {
  Future<User> getProfile() async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/me'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return User.fromJSON(data['data']['user']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load profile');
    }
  }

  /// Every field is optional and only the ones passed are sent: the backend
  /// COALESCEs a missing field onto what's already stored, so omitting one
  /// leaves it alone. An empty string is how a name gets cleared.
  Future<User> updateProfile({
    String? firstName,
    String? lastName,
    String? username,
    String? bio,
    String? avatarUrl,
  }) async {
    final token = await AuthService().getToken();

    final response = await http.put(
      Uri.parse('${ApiConfig.baseUrl}/users/me'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        if (firstName != null) 'first_name': firstName,
        if (lastName != null) 'last_name': lastName,
        if (username != null) 'username': username,
        if (bio != null) 'bio': bio,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      }),
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return User.fromJSON(data['data']['user']);
    } else {
      throw ApiClient.errorFrom(data, 'Failed to update profile');
    }
  }

  Future<User> getPublicProfile(int userId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return User.fromJSON(data['data']['user']);
    } else {
      throw ApiClient.errorFrom(data, 'User not found');
    }
  }

  /// Resolves an @name to a user id, for turning a mention into a link.
  ///
  /// Cached for the app's life, MISSES INCLUDED: a name that is not a user will
  /// not become one while the post is on screen, and without that every rebuild
  /// would ask again.
  static final Map<String, int?> _idByUsername = {};

  Future<int?> getUserIdByUsername(String username) async {
    final key = username.toLowerCase();
    if (_idByUsername.containsKey(key)) return _idByUsername[key];

    try {
      final token = await AuthService().getToken();
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/users/by-username/$username'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode != 200) {
        _idByUsername[key] = null;
        return null;
      }

      final data = ApiClient.decode(response);
      final id = data['data']?['user']?['id'] as int?;
      _idByUsername[key] = id;
      return id;
    } catch (_) {
      _idByUsername[key] = null;
      return null;
    }
  }

  /// People matching what has been typed after an @. Empty for an empty query:
  /// a picker that lists everyone before a letter is typed is not a picker.
  Future<List<User>> searchUsers(String query, {int limit = 6}) async {
    if (query.trim().isEmpty) return [];

    try {
      final token = await AuthService().getToken();
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/users/search',
      ).replace(queryParameters: {'q': query, 'limit': '$limit'});

      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode != 200) return [];

      final data = ApiClient.decode(response);
      final List<dynamic> rows = data['data']?['users'] ?? [];
      return rows.map((e) => User.fromJSON(e)).toList();
    } catch (_) {
      return [];
    }
  }
}
