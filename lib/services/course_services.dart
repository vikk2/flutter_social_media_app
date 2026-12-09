import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;
import 'package:kaifinn_mobile/services/api_client.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import '../config/api_config.dart';
import '../models/course.dart';

class CoursesService {
  Future<List<CourseSummary>> getCourses({String? category}) async {
    final token = await AuthService().getToken();

    final uri = Uri.parse('${ApiConfig.baseUrl}/courses').replace(
      queryParameters: category != null && category.isNotEmpty
          ? {'category': category}
          : null,
    );

    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final List<dynamic> coursesJson = data['data']?['courses'] ?? [];
      return coursesJson.map((json) => CourseSummary.fromJson(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load courses');
    }
  }

  Future<CourseDetail> getCourseDetail(int courseId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/courses/$courseId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return CourseDetail.fromJson(data['data']['course']);
    } else {
      throw ApiClient.errorFrom(data, 'Course not found');
    }
  }

  /// Saves the course if it isn't saved, removes it if it is. Returns the
  /// state it left you in.
  Future<bool> toggleSave(int courseId) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/courses/$courseId/save'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return data['data']['saved'] ?? false;
    } else {
      throw ApiClient.errorFrom(data, 'Failed to save course');
    }
  }

  /// Enrols if you aren't, leaves if you are. The count moves with the row on
  /// the server, so it comes back rather than being guessed at here.
  Future<({bool enrolled, int enrollmentCount})> toggleEnroll(
    int courseId,
  ) async {
    final token = await AuthService().getToken();

    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/courses/$courseId/enroll'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      return (
        enrolled: (data['data']['enrolled'] ?? false) as bool,
        enrollmentCount: (data['data']['enrollment_count'] ?? 0) as int,
      );
    } else {
      throw ApiClient.errorFrom(data, 'Failed to update enrollment');
    }
  }

  /// The courses a profile has enrolled in, newest first.
  Future<List<CourseSummary>> getEnrolledCourses(int userId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/enrollments'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final List<dynamic> coursesJson = data['data']?['courses'] ?? [];
      return coursesJson.map((json) => CourseSummary.fromJson(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load enrolled courses');
    }
  }

  /// The courses a profile has saved for later, newest first.
  Future<List<CourseSummary>> getSavedCourses(int userId) async {
    final token = await AuthService().getToken();

    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/courses'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = ApiClient.decode(response);

    if (response.statusCode == 200) {
      final List<dynamic> coursesJson = data['data']?['courses'] ?? [];
      return coursesJson.map((json) => CourseSummary.fromJson(json)).toList();
    } else {
      throw ApiClient.errorFrom(data, 'Failed to load saved courses');
    }
  }
}

/// What this session last knew about which courses are saved, so the catalogue,
/// the detail screen and the profile tab agree without refetching — the same
/// shape [FollowStore] has for follows.
class SavedCourseStore {
  static final ValueNotifier<int> version = ValueNotifier(0);

  static final Map<int, bool> _saved = {};

  static bool? get(int courseId) => _saved[courseId];

  static void set(int courseId, bool saved) {
    if (_saved[courseId] == saved) return;
    _saved[courseId] = saved;
    version.value++;
  }

  static void clear() {
    if (_saved.isEmpty) return;
    _saved.clear();
    version.value++;
  }
}
