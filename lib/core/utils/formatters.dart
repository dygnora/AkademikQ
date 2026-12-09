import 'dart:math';

/// Formatting & normalization helpers.
class AppFormatters {
  const AppFormatters._();

  /// Normalizes a course name for `courses.normalized_name` uniqueness checks.
  static String normalizeCourseName(String name) {
    return name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Generates a unique respondent code matching `RSP-YYYY-XXXXXX`.
  static String generateRespondentCode() {
    final year = DateTime.now().year;
    final millisPart = DateTime.now().millisecondsSinceEpoch % 100000;
    final randomPart = Random().nextInt(90) + 10;
    return 'RSP-$year-${millisPart.toString().padLeft(5, '0')}$randomPart';
  }
}
