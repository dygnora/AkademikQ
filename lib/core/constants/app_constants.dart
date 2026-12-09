/// Application-wide constants and domain enums matching Supabase types.
class AppConstants {
  const AppConstants._();

  static const String appName = 'AkademikQ';
  static const String appSubtitle = 'Pengumpulan Data Kuesioner Akademik';

  static const List<String> classTypes = ['Reguler', 'Malam', 'Shift'];
  static const List<int> attendanceSemesters = [1, 2, 3, 4];

  static const double minGpa = 0.00;
  static const double maxGpa = 4.00;
  static const double minAttendanceScore = 0.0;
  static const double maxAttendanceScore = 100.0;
}

enum UserRole {
  admin('admin'),
  interviewer('interviewer');

  const UserRole(this.dbValue);
  final String dbValue;

  static UserRole fromDb(String value) {
    return UserRole.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => UserRole.interviewer,
    );
  }
}

enum ClassType {
  reguler('Reguler'),
  malam('Malam'),
  shift('Shift');

  const ClassType(this.dbValue);
  final String dbValue;

  static ClassType fromDb(String value) {
    return ClassType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => ClassType.reguler,
    );
  }
}

enum AssessmentStatus {
  draft('DRAFT'),
  submitted('SUBMITTED'),
  locked('LOCKED');

  const AssessmentStatus(this.dbValue);
  final String dbValue;

  bool get isLocked => this == submitted || this == locked;

  static AssessmentStatus fromDb(String value) {
    return AssessmentStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AssessmentStatus.draft,
    );
  }
}

enum AttendanceStatus {
  notStarted('NOT_STARTED', 'Belum Diisi'),
  inProgress('IN_PROGRESS', 'Sebagian'),
  complete('COMPLETE', 'Lengkap');

  const AttendanceStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AttendanceStatus fromDb(String value) {
    return AttendanceStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AttendanceStatus.notStarted,
    );
  }
}
