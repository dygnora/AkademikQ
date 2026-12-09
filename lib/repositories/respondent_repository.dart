import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../models/respondent.dart';
import '../services/supabase_service.dart';

/// Data access for student respondents (`public.respondents`).
class RespondentRepository {
  RespondentRepository(this._client);

  final SupabaseClient _client;

  Future<bool> existsByNim(String nim, {String? excludeId}) async {
    var query = _client
        .from('respondents')
        .select('id')
        .eq('nim', nim.trim());
    if (excludeId != null) {
      query = query.neq('id', excludeId);
    }
    final existing = await query.maybeSingle();
    return existing != null;
  }

  Future<Respondent> createRespondent({
    required String fullName,
    required String nim,
    required ClassType classType,
    required String studyProgramId,
    required String concentrationId,
    required int cohortYear,
    required bool consentObtained,
  }) async {
    final userId = _client.auth.currentUser?.id;
    final inserted = await _client
        .from('respondents')
        .insert({
          'respondent_code': AppFormatters.generateRespondentCode(),
          'full_name': fullName.trim(),
          'nim': nim.trim(),
          'class_type': classType.dbValue,
          'study_program_id': studyProgramId,
          'concentration_id': concentrationId,
          'cohort_year': cohortYear,
          'consent_obtained': consentObtained,
          'created_by': ?userId,
        })
        .select()
        .single();
    return Respondent.fromJson(inserted);
  }

  Future<Respondent> updateRespondent({
    required String id,
    required String fullName,
    required String nim,
    required ClassType classType,
    required String studyProgramId,
    required String concentrationId,
    required int cohortYear,
    required bool consentObtained,
  }) async {
    final updated = await _client
        .from('respondents')
        .update({
          'full_name': fullName.trim(),
          'nim': nim.trim(),
          'class_type': classType.dbValue,
          'study_program_id': studyProgramId,
          'concentration_id': concentrationId,
          'cohort_year': cohortYear,
          'consent_obtained': consentObtained,
        })
        .eq('id', id)
        .select()
        .single();
    return Respondent.fromJson(updated);
  }

  Future<Respondent?> fetchById(String id) async {
    final row = await _client
        .from('respondents')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (row == null) return null;
    return Respondent.fromJson(row);
  }
}

final respondentRepositoryProvider = Provider<RespondentRepository>((ref) {
  return RespondentRepository(ref.watch(supabaseClientProvider));
});
