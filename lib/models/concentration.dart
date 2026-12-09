/// Master concentration (`public.concentrations`).
class Concentration {
  const Concentration({
    required this.id,
    required this.studyProgramId,
    required this.name,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String studyProgramId;
  final String name;
  final bool isActive;
  final DateTime createdAt;

  factory Concentration.fromJson(Map<String, dynamic> json) {
    return Concentration(
      id: json['id'] as String,
      studyProgramId: json['study_program_id'] as String,
      name: json['name'] as String,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'study_program_id': studyProgramId,
        'name': name.trim(),
        'is_active': isActive,
      };
}
