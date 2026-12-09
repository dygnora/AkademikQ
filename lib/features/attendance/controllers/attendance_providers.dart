import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/attendance_record.dart';
import '../../../repositories/attendance_repository.dart';

class RespondentAttendanceOverview {
  const RespondentAttendanceOverview({
    required this.statusBySemester,
    required this.recordsByCourseId,
  });

  final Map<int, AttendanceStatus> statusBySemester;
  final Map<String, AttendanceRecord> recordsByCourseId;

  bool get isAllComplete => AppConstants.attendanceSemesters.every(
        (s) => statusBySemester[s] == AttendanceStatus.complete,
      );

  double? get averageScore {
    if (recordsByCourseId.isEmpty) return null;
    final total = recordsByCourseId.values
        .fold<double>(0, (sum, r) => sum + r.attendanceScore);
    return total / recordsByCourseId.length;
  }
}

final respondentAttendanceOverviewProvider =
    FutureProvider.family<RespondentAttendanceOverview, String>((
      ref,
      respondentId,
    ) async {
      final repo = ref.watch(attendanceRepositoryProvider);
      final statuses = await repo.fetchSemesterStatuses(respondentId);
      final records = await repo.fetchAttendanceRecords(respondentId);

      final statusMap = <int, AttendanceStatus>{
        for (final s in AppConstants.attendanceSemesters)
          s: AttendanceStatus.notStarted,
      };
      for (final item in statuses) {
        statusMap[item.semester] = item.status;
      }

      final recordMap = <String, AttendanceRecord>{
        for (final r in records) r.courseId: r,
      };

      return RespondentAttendanceOverview(
        statusBySemester: statusMap,
        recordsByCourseId: recordMap,
      );
    });
