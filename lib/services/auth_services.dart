import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class AuthService {
  Future<String> register(
    String firstName,
    String lastName,
    String username,
    String email,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'first_name': firstName,
        'last_name': lastName,
        'username': username,
        'email': email,
        'password': password,
      }),
    );

    final resp = jsonDecode(response.body);

    if (response.statusCode == 201) {
      String token = resp['data']['auth']['token'];
      await _saveToken(token);
      return token;
    } else {
      throw Exception(resp['message'] ?? 'Registration failed');
    }
  }

  Future<String> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );

    final resp = jsonDecode(response.body);

    if (response.statusCode == 200) {
      String token = resp['data']['auth']['token'];
      await _saveToken(token);
      return token;
    } else {
      throw Exception(resp['message'] ?? 'Login failed');
    }
  }

  Future<void> logout() async {
    final token = await getToken();

    if (token != null) {
      try {
        await http
            .post(
              Uri.parse('${ApiConfig.baseUrl}/auth/logout'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }

    await removeToken();
  }

  Future<void> _saveToken(String token) async {
    final pref = await SharedPreferences.getInstance();
    await pref.setString('jwt_token', token);
  }

  Future<String?> getToken() async {
    final pref = await SharedPreferences.getInstance();
    return pref.getString('jwt_token');
  }

  Future<void> removeToken() async {
    final pref = await SharedPreferences.getInstance();
    await pref.remove('jwt_token');
  }
}
