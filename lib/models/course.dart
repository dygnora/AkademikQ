import '../core/utils/formatters.dart';

/// Master course (`public.courses`).
class Course {
  const Course({
    required this.id,
    required this.studyProgramId,
    required this.concentrationId,
    required this.cohortYear,
    required this.semester,
    required this.courseName,
    required this.normalizedName,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String studyProgramId;
  final String concentrationId;
  final int cohortYear;
  final int semester;
  final String courseName;
  final String normalizedName;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: json['id'] as String,
      studyProgramId: json['study_program_id'] as String,
      concentrationId: json['concentration_id'] as String,
      cohortYear: json['cohort_year'] as int,
      semester: json['semester'] as int,
      courseName: json['course_name'] as String,
      normalizedName: json['normalized_name'] as String,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'study_program_id': studyProgramId,
        'concentration_id': concentrationId,
        'cohort_year': cohortYear,
        'semester': semester,
        'course_name': courseName.trim(),
        'normalized_name': AppFormatters.normalizeCourseName(courseName),
        'is_active': isActive,
      };
}
