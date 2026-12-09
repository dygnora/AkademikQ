import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/answer_option.dart';
import '../models/assessment_answer.dart';
import '../models/assessment_submission.dart';
import '../models/instrument.dart';
import '../models/question.dart';
import '../services/supabase_service.dart';

/// Data access for instruments, questions, answer options, and submissions.
class AssessmentRepository {
  AssessmentRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------------------
  // Instruments, Questions & Answer Options
  // ---------------------------------------------------------------------------
  Future<List<Instrument>> fetchAllInstruments() async {
    final rows = await _client
        .from('instruments')
        .select()
        .order('created_at', ascending: false);
    return rows.map((e) => Instrument.fromJson(e)).toList();
  }

  Future<Instrument?> fetchActiveInstrument() async {
    final row = await _client
        .from('instruments')
        .select()
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    return Instrument.fromJson(row);
  }

  Future<Instrument> createInstrument({
    required String name,
    required String version,
    String? referenceTitle,
    String? referenceDoi,
  }) async {
    final inserted = await _client
        .from('instruments')
        .insert({
          'name': name.trim(),
          'version': version.trim(),
          if (referenceTitle != null && referenceTitle.trim().isNotEmpty)
            'reference_title': referenceTitle.trim(),
          if (referenceDoi != null && referenceDoi.trim().isNotEmpty)
            'reference_doi': referenceDoi.trim(),
          'scale_type': 'Likert',
          'scale_count': 4,
          'is_active': false,
        })
        .select()
        .single();
    return Instrument.fromJson(inserted);
  }

  Future<void> setInstrumentActive({
    required String instrumentId,
    required bool isActive,
  }) async {
    if (isActive) {
      await _client
          .from('instruments')
          .update({'is_active': false})
          .neq('id', instrumentId);
    }
    await _client
        .from('instruments')
        .update({'is_active': isActive})
        .eq('id', instrumentId);
  }

  Future<void> updateInstrument({
    required String id,
    required String name,
    required String version,
    String? referenceTitle,
    String? referenceDoi,
  }) async {
    await _client.from('instruments').update({
      'name': name.trim(),
      'version': version.trim(),
      'reference_title':
          referenceTitle != null && referenceTitle.trim().isNotEmpty
              ? referenceTitle.trim()
              : null,
      'reference_doi': referenceDoi != null && referenceDoi.trim().isNotEmpty
          ? referenceDoi.trim()
          : null,
    }).eq('id', id);
  }

  Future<void> deleteInstrument(String id) async {
    await _client.from('instruments').delete().eq('id', id);
  }

  Future<List<Question>> fetchQuestions(
    String instrumentId, {
    bool activeOnly = true,
  }) async {
    var query = _client
        .from('questions')
        .select()
        .eq('instrument_id', instrumentId);
    if (activeOnly) {
      query = query.eq('is_active', true);
    }
    final rows = await query.order('question_order', ascending: true);
    return rows.map((e) => Question.fromJson(e)).toList();
  }

  Future<Question> createQuestion({
    required String instrumentId,
    required String questionCode,
    required String questionText,
    String? dimension,
    required int questionOrder,
    required bool isReverseScored,
  }) async {
    final inserted = await _client
        .from('questions')
        .insert({
          'instrument_id': instrumentId,
          'question_code': questionCode.trim(),
          'question_text': questionText.trim(),
          if (dimension != null && dimension.trim().isNotEmpty)
            'dimension': dimension.trim(),
          'question_order': questionOrder,
          'is_reverse_scored': isReverseScored,
          'is_active': true,
        })
        .select()
        .single();
    return Question.fromJson(inserted);
  }

  Future<void> updateQuestion({
    required String id,
    required String questionCode,
    required String questionText,
    String? dimension,
    required int questionOrder,
    required bool isReverseScored,
    required bool isActive,
  }) async {
    await _client.from('questions').update({
      'question_code': questionCode.trim(),
      'question_text': questionText.trim(),
      'dimension':
          dimension != null && dimension.trim().isNotEmpty
              ? dimension.trim()
              : null,
      'question_order': questionOrder,
      'is_reverse_scored': isReverseScored,
      'is_active': isActive,
    }).eq('id', id);
  }

  Future<void> deleteQuestion(String id) async {
    await _client.from('questions').delete().eq('id', id);
  }

  Future<List<AnswerOption>> fetchAnswerOptions(String instrumentId) async {
    final rows = await _client
        .from('answer_options')
        .select()
        .eq('instrument_id', instrumentId)
        .order('option_order', ascending: true);
    return rows.map((e) => AnswerOption.fromJson(e)).toList();
  }

  Future<AnswerOption> createAnswerOption({
    required String instrumentId,
    required String optionLabel,
    required double scoreValue,
    required int optionOrder,
  }) async {
    final inserted = await _client
        .from('answer_options')
        .insert({
          'instrument_id': instrumentId,
          'option_label': optionLabel.trim(),
          'score_value': scoreValue,
          'option_order': optionOrder,
        })
        .select()
        .single();
    return AnswerOption.fromJson(inserted);
  }

  Future<void> updateAnswerOption({
    required String id,
    required String optionLabel,
    required double scoreValue,
    required int optionOrder,
  }) async {
    await _client.from('answer_options').update({
      'option_label': optionLabel.trim(),
      'score_value': scoreValue,
      'option_order': optionOrder,
    }).eq('id', id);
  }

  Future<void> deleteAnswerOption(String id) async {
    await _client.from('answer_options').delete().eq('id', id);
  }

  // ---------------------------------------------------------------------------
  // Submissions & Answers
  // ---------------------------------------------------------------------------
  Future<AssessmentSubmission?> fetchSubmissionByRespondent(
    String respondentId,
  ) async {
    final row = await _client
        .from('assessment_submissions')
        .select()
        .eq('respondent_id', respondentId)
        .maybeSingle();
    if (row == null) return null;
    return AssessmentSubmission.fromJson(row);
  }

  Future<AssessmentSubmission> getOrCreateDraftSubmission({
    required String respondentId,
    required String instrumentId,
  }) async {
    final existing = await fetchSubmissionByRespondent(respondentId);
    if (existing != null) return existing;

    final inserted = await _client
        .from('assessment_submissions')
        .insert({
          'respondent_id': respondentId,
          'instrument_id': instrumentId,
          'status': 'DRAFT',
        })
        .select()
        .single();
    return AssessmentSubmission.fromJson(inserted);
  }

  Future<List<AssessmentAnswer>> fetchAnswers(String submissionId) async {
    final rows = await _client
        .from('assessment_answers')
        .select()
        .eq('submission_id', submissionId);
    return rows.map((e) => AssessmentAnswer.fromJson(e)).toList();
  }

  Future<void> upsertAnswer({
    required String submissionId,
    required String questionId,
    required String instrumentId,
    required String answerOptionId,
  }) async {
    await _client.from('assessment_answers').upsert(
          {
            'submission_id': submissionId,
            'question_id': questionId,
            'instrument_id': instrumentId,
            'answer_option_id': answerOptionId,
          },
          onConflict: 'submission_id,question_id',
        );
  }

  /// Saves GPA and locks the submission (`LOCKED`) in a single atomic update.
  /// Database triggers enforce all questions answered, GPA present, and immutability.
  Future<AssessmentSubmission> submitAndLockAssessment({
    required String submissionId,
    required double gpa,
  }) async {
    final userId = _client.auth.currentUser?.id;
    final updated = await _client
        .from('assessment_submissions')
        .update({
          'gpa': gpa,
          'status': 'LOCKED',
          'submitted_by': ?userId,
        })
        .eq('id', submissionId)
        .select()
        .single();
    return AssessmentSubmission.fromJson(updated);
  }
}

final assessmentRepositoryProvider = Provider<AssessmentRepository>((ref) {
  return AssessmentRepository(ref.watch(supabaseClientProvider));
});
