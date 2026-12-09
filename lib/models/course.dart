class CourseSummary {
  final int id;
  final String title;
  final String? thumbnailUrl;
  final double? durationHours;
  final double price;
  final int enrollmentCount;
  final String? instructorName;

  /// Whether the signed-in user has saved this course for later.
  final bool isSaved;

  CourseSummary({
    required this.id,
    required this.title,
    this.thumbnailUrl,
    this.durationHours,
    required this.price,
    required this.enrollmentCount,
    this.instructorName,
    this.isSaved = false,
  });

  factory CourseSummary.fromJson(Map<String, dynamic> json) {
    return CourseSummary(
      id: json['id'],
      title: json['title'],
      thumbnailUrl: json['thumbnail_url'],
      durationHours: json['duration_hours'] != null
          ? (json['duration_hours'] as num).toDouble()
          : null,
      price: (json['price'] as num).toDouble(),
      enrollmentCount: json['enrollment_count'] ?? 0,
      instructorName: json['instructor_name'],
      isSaved: json['is_saved'] ?? false,
    );
  }
}

class CourseDetail {
  final int id;
  final String title;
  final String? description;
  final String? thumbnailUrl;
  final String? category;
  final double? durationHours;
  final double price;
  final int enrollmentCount;
  final String? instructorName;
  final String? instructorBio;

  final bool isSaved;

  final bool isEnrolled;

  CourseDetail({
    required this.id,
    required this.title,
    this.description,
    this.thumbnailUrl,
    this.category,
    this.durationHours,
    required this.price,
    required this.enrollmentCount,
    this.instructorName,
    this.instructorBio,
    this.isSaved = false,
    this.isEnrolled = false,
  });

  factory CourseDetail.fromJson(Map<String, dynamic> json) {
    return CourseDetail(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      thumbnailUrl: json['thumbnail_url'],
      category: json['category'],
      durationHours: json['duration_hours'] != null
          ? (json['duration_hours'] as num).toDouble()
          : null,
      price: (json['price'] as num).toDouble(),
      enrollmentCount: json['enrollment_count'] ?? 0,
      instructorName: json['instructor_name'],
      instructorBio: json['instructor_bio'],
      isSaved: json['is_saved'] ?? false,
      isEnrolled: json['is_enrolled'] ?? false,
    );
  }
}
