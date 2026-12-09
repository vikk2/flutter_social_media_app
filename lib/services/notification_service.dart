import 'package:http/http.dart' as http;
import 'package:kaifinn_mobile/models/notification.dart';

import '../config/api_config.dart';
import 'api_client.dart';
import 'auth_services.dart';

class NotificationService {
  Future<NotificationPage> getNotifications() async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/notifications/'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode != 200) {
      throw ApiClient.errorFrom(data, 'Failed to load notifications');
    }

    final payload = data['data'] ?? {};
    final List<dynamic> rows = payload['notifications'] ?? [];

    return NotificationPage(
      notifications: rows.map((e) => AppNotification.fromJson(e)).toList(),
      unreadCount: payload['unread_count'] ?? 0,
    );
  }

  /// Fire and forget from the caller's point of view: the row is already shown
  /// as read, and a failed mark is not worth interrupting anyone over.
  Future<void> markRead(int id) async {
    final token = await AuthService().getToken();
    await http.post(
      Uri.parse('${ApiConfig.baseUrl}/notifications/read/$id'),
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<void> markAllRead() async {
    final token = await AuthService().getToken();
    await http.post(
      Uri.parse('${ApiConfig.baseUrl}/notifications/read-all'),
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<void> delete(int id) async {
    final token = await AuthService().getToken();
    await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/notifications/$id'),
      headers: {'Authorization': 'Bearer $token'},
    );
  }
}
