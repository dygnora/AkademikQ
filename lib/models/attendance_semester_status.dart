import '../core/constants/app_constants.dart';

/// Semester-level attendance completion status (`public.attendance_semester_status`).
class AttendanceSemesterStatus {
  const AttendanceSemesterStatus({
    required this.id,
    required this.respondentId,
    required this.semester,
    required this.status,
    this.completedAt,
    required this.updatedAt,
  });

  final String id;
  final String respondentId;
  final int semester;
  final AttendanceStatus status;
  final DateTime? completedAt;
  final DateTime updatedAt;

  factory AttendanceSemesterStatus.fromJson(Map<String, dynamic> json) {
    return AttendanceSemesterStatus(
      id: json['id'] as String,
      respondentId: json['respondent_id'] as String,
      semester: json['semester'] as int,
      status: AttendanceStatus.fromDb(json['status'] as String),
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
