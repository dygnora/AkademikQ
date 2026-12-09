import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/formatters.dart';
import '../models/concentration.dart';
import '../models/course.dart';
import '../models/study_program.dart';
import '../services/supabase_service.dart';

/// Data access for master study programs, concentrations, and courses.
class MasterRepository {
  MasterRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------------------
  // Study Programs
  // ---------------------------------------------------------------------------
  Future<List<StudyProgram>> fetchStudyPrograms({bool activeOnly = false}) async {
    var query = _client.from('study_programs').select();
    if (activeOnly) {
      query = query.eq('is_active', true);
    }
    final rows = await query.order('name', ascending: true);
    return rows.map((e) => StudyProgram.fromJson(e)).toList();
  }

  Future<StudyProgram> createStudyProgram(String name) async {
    final inserted = await _client
        .from('study_programs')
        .insert({'name': name.trim(), 'is_active': true})
        .select()
        .single();
    return StudyProgram.fromJson(inserted);
  }

  Future<void> updateStudyProgram({
    required String id,
    required String name,
    required bool isActive,
  }) async {
    await _client
        .from('study_programs')
        .update({'name': name.trim(), 'is_active': isActive})
        .eq('id', id);
  }

  // ---------------------------------------------------------------------------
  // Concentrations
  // ---------------------------------------------------------------------------
  Future<List<Concentration>> fetchConcentrations({
    String? studyProgramId,
    bool activeOnly = false,
  }) async {
    var query = _client.from('concentrations').select();
    if (studyProgramId != null) {
      query = query.eq('study_program_id', studyProgramId);
    }
    if (activeOnly) {
      query = query.eq('is_active', true);
    }
    final rows = await query.order('name', ascending: true);
    return rows.map((e) => Concentration.fromJson(e)).toList();
  }

  Future<Concentration> createConcentration({
    required String studyProgramId,
    required String name,
  }) async {
    final inserted = await _client
        .from('concentrations')
        .insert({
          'study_program_id': studyProgramId,
          'name': name.trim(),
          'is_active': true,
        })
        .select()
        .single();
    return Concentration.fromJson(inserted);
  }

  Future<void> updateConcentration({
    required String id,
    required String name,
    required bool isActive,
  }) async {
    await _client
        .from('concentrations')
        .update({'name': name.trim(), 'is_active': isActive})
        .eq('id', id);
  }

  // ---------------------------------------------------------------------------
  // Master Courses
  // ---------------------------------------------------------------------------
  Future<List<Course>> fetchCourses({
    required String studyProgramId,
    required String concentrationId,
    required int cohortYear,
    required int semester,
    bool activeOnly = false,
  }) async {
    var query = _client
        .from('courses')
        .select()
        .eq('study_program_id', studyProgramId)
        .eq('concentration_id', concentrationId)
        .eq('cohort_year', cohortYear)
        .eq('semester', semester);
    if (activeOnly) {
      query = query.eq('is_active', true);
    }
    final rows = await query.order('course_name', ascending: true);
    return rows.map((e) => Course.fromJson(e)).toList();
  }

  Future<Course> createCourse({
    required String studyProgramId,
    required String concentrationId,
    required int cohortYear,
    required int semester,
    required String courseName,
  }) async {
    final trimmed = courseName.trim();
    final inserted = await _client
        .from('courses')
        .insert({
          'study_program_id': studyProgramId,
          'concentration_id': concentrationId,
          'cohort_year': cohortYear,
          'semester': semester,
          'course_name': trimmed,
          'normalized_name': AppFormatters.normalizeCourseName(trimmed),
          'is_active': true,
        })
        .select()
        .single();
    return Course.fromJson(inserted);
  }

  Future<void> updateCourse({
    required String id,
    required String courseName,
    required bool isActive,
  }) async {
    final trimmed = courseName.trim();
    await _client
        .from('courses')
        .update({
          'course_name': trimmed,
          'normalized_name': AppFormatters.normalizeCourseName(trimmed),
          'is_active': isActive,
        })
        .eq('id', id);
  }
}

final masterRepositoryProvider = Provider<MasterRepository>((ref) {
  return MasterRepository(ref.watch(supabaseClientProvider));
});
