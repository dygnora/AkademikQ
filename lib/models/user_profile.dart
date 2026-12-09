import '../core/constants/app_constants.dart';

/// Authenticated staff user profile (`public.profiles`).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fullName;
  final UserRole role;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isAdmin => role == UserRole.admin;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      role: UserRole.fromDb(json['role'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
