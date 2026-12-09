/// Self-assessment question (`public.questions`).
class Question {
  const Question({
    required this.id,
    required this.instrumentId,
    required this.questionCode,
    required this.questionText,
    this.dimension,
    required this.questionOrder,
    required this.isReverseScored,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String instrumentId;
  final String questionCode;
  final String questionText;
  final String? dimension;
  final int questionOrder;
  final bool isReverseScored;
  final bool isActive;
  final DateTime createdAt;

  factory Question.fromJson(Map<String, dynamic> json) {
    return Question(
      id: json['id'] as String,
      instrumentId: json['instrument_id'] as String,
      questionCode: json['question_code'] as String,
      questionText: json['question_text'] as String,
      dimension: json['dimension'] as String?,
      questionOrder: json['question_order'] as int,
      isReverseScored: json['is_reverse_scored'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
