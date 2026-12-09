/// Likert answer option (`public.answer_options`).
class AnswerOption {
  const AnswerOption({
    required this.id,
    required this.instrumentId,
    required this.optionLabel,
    required this.scoreValue,
    required this.optionOrder,
    required this.createdAt,
  });

  final String id;
  final String instrumentId;
  final String optionLabel;
  final double scoreValue;
  final int optionOrder;
  final DateTime createdAt;

  factory AnswerOption.fromJson(Map<String, dynamic> json) {
    return AnswerOption(
      id: json['id'] as String,
      instrumentId: json['instrument_id'] as String,
      optionLabel: json['option_label'] as String,
      scoreValue: (json['score_value'] as num).toDouble(),
      optionOrder: json['option_order'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
