import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import '../models/attendance_record.dart';
import '../models/attendance_semester_status.dart';
import '../models/course.dart';
import '../models/respondent.dart';
import '../services/supabase_service.dart';

/// Data access for semester attendance statuses and per-course attendance records.
class AttendanceRepository {
  AttendanceRepository(this._client);

  final SupabaseClient _client;

  Future<List<AttendanceSemesterStatus>> fetchSemesterStatuses(
    String respondentId,
  ) async {
    final rows = await _client
        .from('attendance_semester_status')
        .select()
        .eq('respondent_id', respondentId)
        .order('semester', ascending: true);
    return rows.map((e) => AttendanceSemesterStatus.fromJson(e)).toList();
  }

  Future<void> upsertSemesterStatus({
    required String respondentId,
    required int semester,
    required AttendanceStatus status,
  }) async {
    await _client.from('attendance_semester_status').upsert(
          {
            'respondent_id': respondentId,
            'semester': semester,
            'status': status.dbValue,
            'completed_at': status == AttendanceStatus.complete
                ? DateTime.now().toUtc().toIso8601String()
                : null,
          },
          onConflict: 'respondent_id,semester',
        );
  }

  Future<List<AttendanceRecord>> fetchAttendanceRecords(
    String respondentId,
  ) async {
    final rows = await _client
        .from('attendance_records')
        .select()
        .eq('respondent_id', respondentId);
    return rows.map((e) => AttendanceRecord.fromJson(e)).toList();
  }

  Future<void> upsertAttendanceRecord({
    required Respondent respondent,
    required Course course,
    required double score,
  }) async {
    final userId = _client.auth.currentUser?.id;
    await _client.from('attendance_records').upsert(
          {
            'respondent_id': respondent.id,
            'course_id': course.id,
            'study_program_id': respondent.studyProgramId,
            'concentration_id': respondent.concentrationId,
            'cohort_year': respondent.cohortYear,
            'semester': course.semester,
            'attendance_score': score,
            'created_by': ?userId,
          },
          onConflict: 'respondent_id,course_id',
        );

    // Ensure semester status moves from NOT_STARTED to IN_PROGRESS if needed.
    final existingStatus = await _client
        .from('attendance_semester_status')
        .select('status')
        .eq('respondent_id', respondent.id)
        .eq('semester', course.semester)
        .maybeSingle();

    if (existingStatus == null ||
        existingStatus['status'] == AttendanceStatus.notStarted.dbValue) {
      await upsertSemesterStatus(
        respondentId: respondent.id,
        semester: course.semester,
        status: AttendanceStatus.inProgress,
      );
    }
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(ref.watch(supabaseClientProvider));
});
