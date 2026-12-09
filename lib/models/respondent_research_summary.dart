import '../core/constants/app_constants.dart';

/// Read-only projection from `public.v_respondent_research_data`.
class RespondentResearchSummary {
  const RespondentResearchSummary({
    required this.respondentId,
    required this.respondentCode,
    required this.fullName,
    required this.nim,
    required this.classType,
    required this.cohortYear,
    required this.studyProgramId,
    required this.concentrationId,
    this.assessmentSubmissionId,
    this.instrumentId,
    this.gpa,
    this.assessmentStatus,
    required this.completedSemesters,
    this.attendanceAverage,
    required this.attendanceCompletionStatus,
  });

  final String respondentId;
  final String respondentCode;
  final String fullName;
  final String nim;
  final ClassType classType;
  final int cohortYear;
  final String studyProgramId;
  final String concentrationId;
  final String? assessmentSubmissionId;
  final String? instrumentId;
  final double? gpa;
  final AssessmentStatus? assessmentStatus;
  final int completedSemesters;
  final double? attendanceAverage;
  final AttendanceStatus attendanceCompletionStatus;

  factory RespondentResearchSummary.fromJson(Map<String, dynamic> json) {
    final rawAssessmentStatus = json['assessment_status'] as String?;
    return RespondentResearchSummary(
      respondentId: json['respondent_id'] as String,
      respondentCode: json['respondent_code'] as String,
      fullName: json['full_name'] as String,
      nim: json['nim'] as String,
      classType: ClassType.fromDb(json['class_type'] as String),
      cohortYear: json['cohort_year'] as int,
      studyProgramId: json['study_program_id'] as String,
      concentrationId: json['concentration_id'] as String,
      assessmentSubmissionId: json['assessment_submission_id'] as String?,
      instrumentId: json['instrument_id'] as String?,
      gpa: (json['gpa'] as num?)?.toDouble(),
      assessmentStatus: rawAssessmentStatus != null
          ? AssessmentStatus.fromDb(rawAssessmentStatus)
          : null,
      completedSemesters: json['completed_semesters'] as int? ?? 0,
      attendanceAverage: (json['attendance_average'] as num?)?.toDouble(),
      attendanceCompletionStatus: AttendanceStatus.fromDb(
        json['attendance_completion_status'] as String? ?? 'NOT_STARTED',
      ),
    );
  }
}
