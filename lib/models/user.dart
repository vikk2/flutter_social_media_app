class User {
  final int id;
  final String username;

  /// Null on someone else's profile: `/users/:id` deliberately leaves the email
  /// out of its public payload, unlike `/users/me`.
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? bio;
  final String? avatarUrl;
  final DateTime? createdAt;

  final bool? isFollowing;

  User({
    required this.id,
    required this.username,
    this.email,
    this.firstName,
    this.lastName,
    this.bio,
    this.avatarUrl,
    this.createdAt,
    this.isFollowing,
  });

  /// The two names joined, or null when neither has been filled in — callers
  /// show the username alone rather than an empty line.
  String? get fullName {
    final parts = [
      firstName,
      lastName,
    ].where((p) => p != null && p.trim().isNotEmpty).map((p) => p!.trim());
    return parts.isEmpty ? null : parts.join(' ');
  }

  factory User.fromJSON(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      username: json['username'],
      email: json['email'],
      firstName: json['first_name'],
      lastName: json['last_name'],
      bio: json['bio'],
      avatarUrl: json['avatar_url'],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      isFollowing: json['is_following'],
    );
  }
}
