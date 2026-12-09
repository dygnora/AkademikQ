/// Per-course attendance score (`public.attendance_records`).
class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.respondentId,
    required this.courseId,
    required this.studyProgramId,
    required this.concentrationId,
    required this.cohortYear,
    required this.semester,
    required this.attendanceScore,
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String respondentId;
  final String courseId;
  final String studyProgramId;
  final String concentrationId;
  final int cohortYear;
  final int semester;
  final double attendanceScore;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: json['id'] as String,
      respondentId: json['respondent_id'] as String,
      courseId: json['course_id'] as String,
      studyProgramId: json['study_program_id'] as String,
      concentrationId: json['concentration_id'] as String,
      cohortYear: json['cohort_year'] as int,
      semester: json['semester'] as int,
      attendanceScore: (json['attendance_score'] as num).toDouble(),
      createdBy: json['created_by'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toUpsertJson() => {
        'respondent_id': respondentId,
        'course_id': courseId,
        'study_program_id': studyProgramId,
        'concentration_id': concentrationId,
        'cohort_year': cohortYear,
        'semester': semester,
        'attendance_score': attendanceScore,
        if (createdBy != null) 'created_by': createdBy,
      };
}
