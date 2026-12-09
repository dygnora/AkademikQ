import '../core/constants/app_constants.dart';

/// Student respondent identity (`public.respondents`).
class Respondent {
  const Respondent({
    required this.id,
    required this.respondentCode,
    required this.fullName,
    required this.nim,
    required this.classType,
    required this.studyProgramId,
    required this.concentrationId,
    required this.cohortYear,
    required this.consentObtained,
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String respondentCode;
  final String fullName;
  final String nim;
  final ClassType classType;
  final String studyProgramId;
  final String concentrationId;
  final int cohortYear;
  final bool consentObtained;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Respondent.fromJson(Map<String, dynamic> json) {
    return Respondent(
      id: json['id'] as String,
      respondentCode: json['respondent_code'] as String,
      fullName: json['full_name'] as String,
      nim: json['nim'] as String,
      classType: ClassType.fromDb(json['class_type'] as String),
      studyProgramId: json['study_program_id'] as String,
      concentrationId: json['concentration_id'] as String,
      cohortYear: json['cohort_year'] as int,
      consentObtained: json['consent_obtained'] as bool? ?? false,
      createdBy: json['created_by'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'respondent_code': respondentCode,
        'full_name': fullName.trim(),
        'nim': nim.trim(),
        'class_type': classType.dbValue,
        'study_program_id': studyProgramId,
        'concentration_id': concentrationId,
        'cohort_year': cohortYear,
        'consent_obtained': consentObtained,
        if (createdBy != null) 'created_by': createdBy,
      };
}
