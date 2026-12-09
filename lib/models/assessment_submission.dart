import '../core/constants/app_constants.dart';

/// Assessment & GPA submission (`public.assessment_submissions`).
class AssessmentSubmission {
  const AssessmentSubmission({
    required this.id,
    required this.respondentId,
    required this.instrumentId,
    this.gpa,
    required this.status,
    this.submittedAt,
    this.lockedAt,
    this.submittedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String respondentId;
  final String instrumentId;
  final double? gpa;
  final AssessmentStatus status;
  final DateTime? submittedAt;
  final DateTime? lockedAt;
  final String? submittedBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isLocked => status.isLocked;

  factory AssessmentSubmission.fromJson(Map<String, dynamic> json) {
    return AssessmentSubmission(
      id: json['id'] as String,
      respondentId: json['respondent_id'] as String,
      instrumentId: json['instrument_id'] as String,
      gpa: (json['gpa'] as num?)?.toDouble(),
      status: AssessmentStatus.fromDb(json['status'] as String),
      submittedAt: json['submitted_at'] != null
          ? DateTime.parse(json['submitted_at'] as String)
          : null,
      lockedAt: json['locked_at'] != null
          ? DateTime.parse(json['locked_at'] as String)
          : null,
      submittedBy: json['submitted_by'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
