import '../constants/app_constants.dart';

/// Reusable input validators for AkademikQ forms.
class AppValidators {
  const AppValidators._();

  static String? requiredText(String? value, {required String fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi';
    }
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Format email tidak valid';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < 6) {
      return 'Kata sandi minimal 6 karakter';
    }
    return null;
  }

  static String? nim(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'NIM wajib diisi';
    }
    if (value.trim().length < 4) {
      return 'NIM tidak valid';
    }
    return null;
  }

  static String? cohortYear(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Angkatan wajib diisi';
    }
    final year = int.tryParse(value.trim());
    if (year == null || year < 2000 || year > 2100) {
      return 'Angkatan harus tahun valid (2000–2100)';
    }
    return null;
  }

  static String? gpa(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'IPK wajib diisi';
    }
    final normalized = value.trim().replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null) {
      return 'Format IPK tidak valid';
    }
    if (parsed < AppConstants.minGpa || parsed > AppConstants.maxGpa) {
      return 'IPK harus berada di antara 0.00 sampai 4.00';
    }
    return null;
  }

  static String? attendanceScore(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Skor absensi wajib diisi';
    }
    final normalized = value.trim().replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null) {
      return 'Format skor tidak valid';
    }
    if (parsed < AppConstants.minAttendanceScore ||
        parsed > AppConstants.maxAttendanceScore) {
      return 'Skor absensi harus berada pada rentang 0–100';
    }
    return null;
  }
}
