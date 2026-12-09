/// Self-assessment instrument (`public.instruments`).
class Instrument {
  const Instrument({
    required this.id,
    required this.name,
    required this.version,
    this.referenceTitle,
    this.referenceDoi,
    required this.scaleType,
    required this.scaleCount,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String version;
  final String? referenceTitle;
  final String? referenceDoi;
  final String scaleType;
  final int scaleCount;
  final bool isActive;
  final DateTime createdAt;

  factory Instrument.fromJson(Map<String, dynamic> json) {
    return Instrument(
      id: json['id'] as String,
      name: json['name'] as String,
      version: json['version'] as String,
      referenceTitle: json['reference_title'] as String?,
      referenceDoi: json['reference_doi'] as String?,
      scaleType: json['scale_type'] as String? ?? 'Likert',
      scaleCount: json['scale_count'] as int? ?? 4,
      isActive: json['is_active'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
