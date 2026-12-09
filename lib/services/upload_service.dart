import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'api_client.dart';
import 'auth_services.dart';

class UploadService {
  Future<String> uploadAvatar(File imageFile) async {
    final token = await AuthService().getToken();

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}/upload/avatar'),
    );

    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      await http.MultipartFile.fromPath('file', imageFile.path),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return data['data']['url'];
    } else {
      throw ApiClient.errorFrom(data, 'Upload failed');
    }
  }

  // Photos and clips share one endpoint and one stored column, so a post's
  // media keeps arriving as a single ordered list.
  Future<String> uploadPostMedia(File file) => uploadPostImage(file);

  Future<String> uploadPostImage(File imageFile) async {
    final token = await AuthService().getToken();

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}/upload/post-image'),
    );

    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      await http.MultipartFile.fromPath('file', imageFile.path),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return data['data']['url'];
    } else {
      throw ApiClient.errorFrom(data, 'Upload failed');
    }
  }
}
