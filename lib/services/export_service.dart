import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import '../models/answer_option.dart';
import '../models/assessment_answer.dart';
import '../models/assessment_submission.dart';
import '../models/attendance_record.dart';
import '../models/attendance_semester_status.dart';
import '../models/concentration.dart';
import '../models/course.dart';
import '../models/instrument.dart';
import '../models/question.dart';
import '../models/respondent.dart';
import '../models/respondent_research_summary.dart';
import '../models/study_program.dart';
import 'csv_export_builder.dart';
import 'research_export_preparer.dart';
import 'respondent_pdf_builder.dart';
import 'supabase_service.dart';
import 'xlsx_export_builder.dart';

/// Generates PDF (per respondent) and CSV (all respondents) exports.
class ExportService {
  ExportService(this._client);

  final SupabaseClient _client;

  // ===========================================================================
  // 1. Export Per Mahasiswa (PDF Detail)
  // ===========================================================================
  Future<void> exportRespondentDetailPdf(String respondentId) async {
    final respRow = await _client
        .from('respondents')
        .select()
        .eq('id', respondentId)
        .single();
    final respondent = Respondent.fromJson(respRow);

    final prodiRow = await _client
        .from('study_programs')
        .select()
        .eq('id', respondent.studyProgramId)
        .maybeSingle();
    final concRow = await _client
        .from('concentrations')
        .select()
        .eq('id', respondent.concentrationId)
        .maybeSingle();

    final prodiName = prodiRow != null ? prodiRow['name'] as String : '-';
    final concName = concRow != null ? concRow['name'] as String : '-';

    // Assessment details
    final subRow = await _client
        .from('assessment_submissions')
        .select()
        .eq('respondent_id', respondentId)
        .maybeSingle();
    final submission =
        subRow != null ? AssessmentSubmission.fromJson(subRow) : null;

    Instrument? instrument;
    var questions = <Question>[];
    var options = <AnswerOption>[];
    var answers = <AssessmentAnswer>[];

    if (submission != null) {
      final instRow = await _client
          .from('instruments')
          .select()
          .eq('id', submission.instrumentId)
          .maybeSingle();
      if (instRow != null) {
        instrument = Instrument.fromJson(instRow);
      }

      final qRows = await _client
          .from('questions')
          .select()
          .eq('instrument_id', submission.instrumentId)
          .order('question_order', ascending: true);
      questions = qRows.map(Question.fromJson).toList();

      final oRows = await _client
          .from('answer_options')
          .select()
          .eq('instrument_id', submission.instrumentId)
          .order('option_order', ascending: true);
      options = oRows.map(AnswerOption.fromJson).toList();

      final aRows = await _client
          .from('assessment_answers')
          .select()
          .eq('submission_id', submission.id);
      answers = aRows.map(AssessmentAnswer.fromJson).toList();
    }

    // Attendance details
    final semRows = await _client
        .from('attendance_semester_status')
        .select()
        .eq('respondent_id', respondentId)
        .order('semester', ascending: true);
    final semStatuses = {
      for (final s in semRows.map(AttendanceSemesterStatus.fromJson))
        s.semester: s.status,
    };

    final recRows = await _client
        .from('attendance_records')
        .select()
        .eq('respondent_id', respondentId)
        .order('semester', ascending: true);
    final records = recRows.map(AttendanceRecord.fromJson).toList();

    final courseRows = await _client
        .from('courses')
        .select()
        .eq('study_program_id', respondent.studyProgramId)
        .eq('concentration_id', respondent.concentrationId)
        .eq('cohort_year', respondent.cohortYear);
    final courseById = {
      for (final c in courseRows.map(Course.fromJson)) c.id: c,
    };

    final pdfBytes = await RespondentPdfBuilder.buildPdfBytes(
      RespondentPdfData(
        respondent: respondent,
        studyProgramName: prodiName,
        concentrationName: concName,
        submission: submission,
        instrument: instrument,
        questions: questions,
        answerOptions: options,
        answers: answers,
        semesterStatuses: semStatuses,
        attendanceRecords: records,
        coursesById: courseById,
        generatedAt: DateTime.now(),
      ),
    );

    final dir = await getTemporaryDirectory();
    final safeNim = respondent.nim.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${dir.path}/AkademikQ_${safeNim}_Detail.pdf');
    await file.writeAsBytes(pdfBytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Laporan Detail Responden: ${respondent.fullName} (${respondent.nim})',
      ),
    );
  }

  // ===========================================================================
  // 2. Export Semua / Terfilter Mahasiswa (CSV & Excel XLSX)
  // ===========================================================================
  Future<void> exportAllRespondentsCsv(
    List<RespondentResearchSummary> summaries, {
    String filterDescription = 'Semua responden',
  }) {
    return exportCsvDataset(
      summaries,
      dataset: CsvDatasetType.rekapResponden,
      filterDescription: filterDescription,
    );
  }

  Future<void> exportCsvDataset(
    List<RespondentResearchSummary> summaries, {
    required CsvDatasetType dataset,
    required String filterDescription,
  }) async {
    final bundle = await _fetchAndPrepareBundle(
      summaries,
      filterDescription: filterDescription,
    );
    final bytes = CsvExportBuilder.buildBytes(bundle, dataset);
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(bundle.exportedAt);
    final file = File('${dir.path}/${dataset.filePrefix}_$stamp.csv');
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: '${dataset.title} AkademikQ (${bundle.respondentCount} responden)',
      ),
    );
  }

  Future<void> exportExcelWorkbook(
    List<RespondentResearchSummary> summaries, {
    required String filterDescription,
  }) async {
    final bundle = await _fetchAndPrepareBundle(
      summaries,
      filterDescription: filterDescription,
    );
    final bytes = XlsxExportBuilder.buildBytes(bundle);
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(bundle.exportedAt);
    final file = File('${dir.path}/AkademikQ_Dataset_Penelitian_$stamp.xlsx');
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text:
            'Workbook Penelitian AkademikQ (${bundle.respondentCount} responden)',
      ),
    );
  }

  Future<PreparedExportBundle> _fetchAndPrepareBundle(
    List<RespondentResearchSummary> summaries, {
    required String filterDescription,
  }) async {
    final respondentIds = summaries.map((s) => s.respondentId).toList();
    if (respondentIds.isEmpty) {
      return ResearchExportPreparer.prepare(
        RawExportInput(
          respondents: const [],
          studyProgramsById: const {},
          concentrationsById: const {},
          instrumentsById: const {},
          submissionsByRespondentId: const {},
          questionsByInstrumentId: const {},
          optionsByInstrumentId: const {},
          answersBySubmissionId: const {},
          semesterStatusesByRespondentId: const {},
          attendanceRecordsByRespondentId: const {},
          coursesById: const {},
          filterDescription: filterDescription,
          exportedAt: DateTime.now(),
        ),
      );
    }

    final baseResults = await Future.wait([
      _client
          .from('respondents')
          .select()
          .inFilter('id', respondentIds),
      _client.from('study_programs').select(),
      _client.from('concentrations').select(),
      _client.from('instruments').select(),
      _client.from('questions').select(),
      _client.from('answer_options').select(),
      _client.from('courses').select(),
      _client
          .from('assessment_submissions')
          .select()
          .inFilter('respondent_id', respondentIds),
      _client
          .from('attendance_semester_status')
          .select()
          .inFilter('respondent_id', respondentIds),
      _client
          .from('attendance_records')
          .select()
          .inFilter('respondent_id', respondentIds),
    ]);

    final respondentById = {
      for (final r in baseResults[0].map(Respondent.fromJson)) r.id: r,
    };
    // Preserve the exact ordering from HistoryScreen (newest first)
    final orderedRespondents = <Respondent>[
      for (final s in summaries)
        if (respondentById.containsKey(s.respondentId))
          respondentById[s.respondentId]!,
    ];

    final studyProgramsById = {
      for (final p in baseResults[1].map(StudyProgram.fromJson)) p.id: p,
    };
    final concentrationsById = {
      for (final c in baseResults[2].map(Concentration.fromJson)) c.id: c,
    };
    final instrumentsById = {
      for (final i in baseResults[3].map(Instrument.fromJson)) i.id: i,
    };

    final questionsByInstrumentId = <String, List<Question>>{};
    for (final q in baseResults[4].map(Question.fromJson)) {
      questionsByInstrumentId.putIfAbsent(q.instrumentId, () => []).add(q);
    }

    final optionsByInstrumentId = <String, List<AnswerOption>>{};
    for (final o in baseResults[5].map(AnswerOption.fromJson)) {
      optionsByInstrumentId.putIfAbsent(o.instrumentId, () => []).add(o);
    }

    final coursesById = {
      for (final c in baseResults[6].map(Course.fromJson)) c.id: c,
    };

    final submissionsByRespondentId = <String, AssessmentSubmission>{};
    final submissionIds = <String>[];
    for (final s in baseResults[7].map(AssessmentSubmission.fromJson)) {
      submissionsByRespondentId[s.respondentId] = s;
      submissionIds.add(s.id);
    }

    final answersBySubmissionId = <String, List<AssessmentAnswer>>{};
    if (submissionIds.isNotEmpty) {
      final ansRows = await _client
          .from('assessment_answers')
          .select()
          .inFilter('submission_id', submissionIds);
      for (final a in ansRows.map(AssessmentAnswer.fromJson)) {
        answersBySubmissionId.putIfAbsent(a.submissionId, () => []).add(a);
      }
    }

    final semesterStatusesByRespondentId =
        <String, Map<int, AttendanceStatus>>{};
    for (final st in baseResults[8].map(AttendanceSemesterStatus.fromJson)) {
      semesterStatusesByRespondentId
          .putIfAbsent(st.respondentId, () => {})[st.semester] = st.status;
    }

    final attendanceRecordsByRespondentId = <String, List<AttendanceRecord>>{};
    for (final rec in baseResults[9].map(AttendanceRecord.fromJson)) {
      attendanceRecordsByRespondentId
          .putIfAbsent(rec.respondentId, () => [])
          .add(rec);
    }

    return ResearchExportPreparer.prepare(
      RawExportInput(
        respondents: orderedRespondents,
        studyProgramsById: studyProgramsById,
        concentrationsById: concentrationsById,
        instrumentsById: instrumentsById,
        submissionsByRespondentId: submissionsByRespondentId,
        questionsByInstrumentId: questionsByInstrumentId,
        optionsByInstrumentId: optionsByInstrumentId,
        answersBySubmissionId: answersBySubmissionId,
        semesterStatusesByRespondentId: semesterStatusesByRespondentId,
        attendanceRecordsByRespondentId: attendanceRecordsByRespondentId,
        coursesById: coursesById,
        filterDescription: filterDescription,
        exportedAt: DateTime.now(),
      ),
    );
  }
}

final exportServiceProvider = Provider<ExportService>((ref) {
  return ExportService(ref.watch(supabaseClientProvider));
});
