/// Individual question answer (`public.assessment_answers`).
class AssessmentAnswer {
  const AssessmentAnswer({
    required this.id,
    required this.submissionId,
    required this.questionId,
    required this.instrumentId,
    required this.answerOptionId,
    required this.createdAt,
  });

  final String id;
  final String submissionId;
  final String questionId;
  final String instrumentId;
  final String answerOptionId;
  final DateTime createdAt;

  factory AssessmentAnswer.fromJson(Map<String, dynamic> json) {
    return AssessmentAnswer(
      id: json['id'] as String,
      submissionId: json['submission_id'] as String,
      questionId: json['question_id'] as String,
      instrumentId: json['instrument_id'] as String,
      answerOptionId: json['answer_option_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toUpsertJson() => {
        'submission_id': submissionId,
        'question_id': questionId,
        'instrument_id': instrumentId,
        'answer_option_id': answerOptionId,
      };
}
