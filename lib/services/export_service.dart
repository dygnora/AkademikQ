import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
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
import 'supabase_service.dart';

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

    final optionById = {for (final o in options) o.id: o};
    final answerByQuestionId = {for (final a in answers) a.questionId: a};

    double? minOptionScore;
    double? maxOptionScore;
    if (options.isNotEmpty) {
      minOptionScore =
          options.map((o) => o.scoreValue).reduce((a, b) => a < b ? a : b);
      maxOptionScore =
          options.map((o) => o.scoreValue).reduce((a, b) => a > b ? a : b);
    }

    double totalRawScore = 0;
    int answeredCount = 0;
    for (final q in questions) {
      final ans = answerByQuestionId[q.id];
      final opt = ans != null ? optionById[ans.answerOptionId] : null;
      if (opt != null && minOptionScore != null && maxOptionScore != null) {
        final effective = q.isReverseScored
            ? (maxOptionScore + minOptionScore) - opt.scoreValue
            : opt.scoreValue;
        totalRawScore += effective;
        answeredCount++;
      }
    }

    double? normalizedIndex;
    if (answeredCount > 0 &&
        minOptionScore != null &&
        maxOptionScore != null &&
        questions.length == answeredCount) {
      final minTotal = minOptionScore * questions.length;
      final maxTotal = maxOptionScore * questions.length;
      if (maxTotal > minTotal) {
        normalizedIndex =
            ((totalRawScore - minTotal) / (maxTotal - minTotal)) * 100;
      }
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

    final allSemComplete = AppConstants.attendanceSemesters.every(
      (s) => semStatuses[s] == AttendanceStatus.complete,
    );
    final attendanceAvg = records.isEmpty
        ? null
        : records.fold<double>(0, (sum, r) => sum + r.attendanceScore) /
            records.length;

    // Build PDF
    final doc = pw.Document();
    final timestamp = DateFormat('dd MMM yyyy HH:mm').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'AkademikQ — Laporan Detail Responden',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Dicetak: $timestamp',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          _pdfSectionTitle('1. Identitas Responden'),
          _pdfKeyValueTable([
            ['Kode Responden', respondent.respondentCode],
            ['Nama Lengkap', respondent.fullName],
            ['NIM', respondent.nim],
            ['Kelas', respondent.classType.dbValue],
            ['Program Studi', prodiName],
            ['Konsentrasi', concName],
            ['Angkatan', '${respondent.cohortYear}'],
          ]),
          pw.SizedBox(height: 14),
          _pdfSectionTitle('2. Ringkasan Akademik & Self Assessment'),
          _pdfKeyValueTable([
            [
              'Instrumen',
              instrument != null
                  ? '${instrument.name} (v${instrument.version})'
                  : '-',
            ],
            [
              'Status Assessment',
              submission?.status.dbValue ?? 'BELUM DIISI',
            ],
            [
              'IPK',
              submission?.gpa != null
                  ? submission!.gpa!.toStringAsFixed(2)
                  : '-',
            ],
            [
              'Total Skor Self Assessment',
              answeredCount > 0 ? totalRawScore.toStringAsFixed(0) : '-',
            ],
            [
              'Indeks Self Assessment (0-100)',
              normalizedIndex != null
                  ? normalizedIndex.toStringAsFixed(2)
                  : '-',
            ],
            [
              'Status Absensi (Sem 1-4)',
              allSemComplete
                  ? 'LENGKAP (4/4 Semester)'
                  : records.isEmpty
                      ? 'BELUM DIISI'
                      : 'SEBAGIAN',
            ],
            [
              allSemComplete
                  ? 'Rata-rata Absensi Final'
                  : 'Rata-rata Absensi Sementara',
              attendanceAvg != null ? attendanceAvg.toStringAsFixed(2) : '-',
            ],
          ]),
          pw.SizedBox(height: 16),
          _pdfSectionTitle('3. Rincian Pertanyaan & Jawaban Self Assessment'),
          if (questions.isEmpty)
            pw.Text('Belum ada data Self Assessment.', style: const pw.TextStyle(fontSize: 10))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              columnWidths: {
                0: const pw.FixedColumnWidth(24),
                1: const pw.FixedColumnWidth(42),
                2: const pw.FlexColumnWidth(2.4),
                3: const pw.FlexColumnWidth(1.3),
                4: const pw.FixedColumnWidth(32),
              },
              headers: ['No', 'Kode', 'Pertanyaan & Dimensi', 'Jawaban', 'Skor'],
              data: questions.asMap().entries.map((entry) {
                final q = entry.value;
                final ans = answerByQuestionId[q.id];
                final opt =
                    ans != null ? optionById[ans.answerOptionId] : null;
                final score = (opt != null &&
                        minOptionScore != null &&
                        maxOptionScore != null)
                    ? (q.isReverseScored
                        ? (maxOptionScore + minOptionScore) - opt.scoreValue
                        : opt.scoreValue)
                    : null;
                final qText = q.dimension != null
                    ? '${q.questionText}\n[Dimensi: ${q.dimension}]'
                    : q.questionText;
                return [
                  '${entry.key + 1}',
                  q.questionCode,
                  qText,
                  opt?.optionLabel ?? '-',
                  score != null ? score.toStringAsFixed(0) : '-',
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 16),
          _pdfSectionTitle('4. Rincian Absensi Mahasiswa (Semester 1-4)'),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: ['Semester', 'Status Kelengkapan'],
            data: AppConstants.attendanceSemesters.map((sem) {
              final st = semStatuses[sem] ?? AttendanceStatus.notStarted;
              return ['Semester $sem', st.label];
            }).toList(),
          ),
          pw.SizedBox(height: 10),
          if (records.isEmpty)
            pw.Text(
              'Belum ada skor mata kuliah tercatat.',
              style: const pw.TextStyle(fontSize: 10),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              columnWidths: {
                0: const pw.FixedColumnWidth(40),
                1: const pw.FlexColumnWidth(3),
                2: const pw.FixedColumnWidth(64),
              },
              headers: ['Sem', 'Mata Kuliah', 'Skor Absensi'],
              data: records.map((r) {
                final courseName = courseById[r.courseId]?.courseName ?? '-';
                return [
                  '${r.semester}',
                  courseName,
                  r.attendanceScore.toStringAsFixed(2),
                ];
              }).toList(),
            ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final safeNim = respondent.nim.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${dir.path}/AkademikQ_${safeNim}_Detail.pdf');
    await file.writeAsBytes(await doc.save());

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Laporan Detail Responden: ${respondent.fullName} (${respondent.nim})',
      ),
    );
  }

  // ===========================================================================
  // 2. Export Semua Mahasiswa (CSV Rekap Penelitian)
  // ===========================================================================
  Future<void> exportAllRespondentsCsv(
    List<RespondentResearchSummary> summaries,
  ) async {
    final prodiRows = await _client.from('study_programs').select();
    final concRows = await _client.from('concentrations').select();
    final subRows = await _client.from('assessment_submissions').select();
    final ansRows = await _client.from('assessment_answers').select();
    final qRows = await _client.from('questions').select();
    final optRows = await _client.from('answer_options').select();
    final attRows = await _client.from('attendance_records').select();

    final prodiMap = {
      for (final p in prodiRows.map(StudyProgram.fromJson)) p.id: p.name,
    };
    final concMap = {
      for (final c in concRows.map(Concentration.fromJson)) c.id: c.name,
    };
    final submissionsByResp = {
      for (final s in subRows.map(AssessmentSubmission.fromJson))
        s.respondentId: s,
    };
    final questionById = {
      for (final q in qRows.map(Question.fromJson)) q.id: q,
    };
    final optionById = {
      for (final o in optRows.map(AnswerOption.fromJson)) o.id: o,
    };

    // Instrument score bounds
    final optionsByInst = <String, List<AnswerOption>>{};
    for (final o in optionById.values) {
      optionsByInst.putIfAbsent(o.instrumentId, () => []).add(o);
    }
    final activeQuestionsCountByInst = <String, int>{};
    for (final q in questionById.values) {
      if (q.isActive) {
        activeQuestionsCountByInst[q.instrumentId] =
            (activeQuestionsCountByInst[q.instrumentId] ?? 0) + 1;
      }
    }

    // Group answers by submissionId
    final answersBySub = <String, List<AssessmentAnswer>>{};
    for (final a in ansRows.map(AssessmentAnswer.fromJson)) {
      answersBySub.putIfAbsent(a.submissionId, () => []).add(a);
    }

    // Group attendance records by respondentId
    final attendanceByResp = <String, List<AttendanceRecord>>{};
    for (final r in attRows.map(AttendanceRecord.fromJson)) {
      attendanceByResp.putIfAbsent(r.respondentId, () => []).add(r);
    }

    final buffer = StringBuffer();
    // UTF-8 BOM for clean Microsoft Excel compatibility
    buffer.write('\uFEFF');

    final headers = [
      'kode_responden',
      'nama_lengkap',
      'nim',
      'kelas',
      'program_studi',
      'konsentrasi',
      'angkatan',
      'status_self_assessment',
      'ipk',
      'jumlah_soal_terjawab',
      'total_skor_self_assessment',
      'indeks_self_assessment_0_100',
      'status_absensi',
      'semester_lengkap',
      'jumlah_mk_tercatat',
      'rata_rata_absensi_sementara',
      'rata_rata_absensi_final',
    ];
    buffer.writeln(headers.map(_csvEscape).join(','));

    for (final item in summaries) {
      final sub = submissionsByResp[item.respondentId];
      final subAnswers = sub != null
          ? (answersBySub[sub.id] ?? <AssessmentAnswer>[])
          : <AssessmentAnswer>[];

      double? totalScore;
      double? normalizedIndex;
      if (sub != null && subAnswers.isNotEmpty) {
        final instOpts = optionsByInst[sub.instrumentId] ?? [];
        if (instOpts.isNotEmpty) {
          final minOpt =
              instOpts.map((o) => o.scoreValue).reduce((a, b) => a < b ? a : b);
          final maxOpt =
              instOpts.map((o) => o.scoreValue).reduce((a, b) => a > b ? a : b);
          double sum = 0;
          for (final ans in subAnswers) {
            final q = questionById[ans.questionId];
            final opt = optionById[ans.answerOptionId];
            if (q != null && opt != null) {
              sum += q.isReverseScored
                  ? (maxOpt + minOpt) - opt.scoreValue
                  : opt.scoreValue;
            }
          }
          totalScore = sum;
          final expectedCount =
              activeQuestionsCountByInst[sub.instrumentId] ?? subAnswers.length;
          if (expectedCount > 0 && maxOpt > minOpt) {
            final minTotal = minOpt * expectedCount;
            final maxTotal = maxOpt * expectedCount;
            normalizedIndex = ((sum - minTotal) / (maxTotal - minTotal)) * 100;
          }
        }
      }

      final respAtt = attendanceByResp[item.respondentId] ?? [];
      final provisionalAvg = respAtt.isEmpty
          ? null
          : respAtt.fold<double>(0, (s, r) => s + r.attendanceScore) /
              respAtt.length;

      final row = [
        item.respondentCode,
        item.fullName,
        item.nim,
        item.classType.dbValue,
        prodiMap[item.studyProgramId] ?? '-',
        concMap[item.concentrationId] ?? '-',
        '${item.cohortYear}',
        item.assessmentStatus?.dbValue ?? 'BELUM_DIISI',
        item.gpa != null ? item.gpa!.toStringAsFixed(2) : '',
        '${subAnswers.length}',
        totalScore != null ? totalScore.toStringAsFixed(0) : '',
        normalizedIndex != null ? normalizedIndex.toStringAsFixed(2) : '',
        item.attendanceCompletionStatus.dbValue,
        '${item.completedSemesters}',
        '${respAtt.length}',
        provisionalAvg != null ? provisionalAvg.toStringAsFixed(2) : '',
        item.attendanceAverage != null
            ? item.attendanceAverage!.toStringAsFixed(2)
            : '',
      ];
      buffer.writeln(row.map(_csvEscape).join(','));
    }

    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/AkademikQ_Rekap_Responden_$stamp.csv');
    await file.writeAsBytes(utf8.encode(buffer.toString()));

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Rekap Data Penelitian AkademikQ (${summaries.length} responden)',
      ),
    );
  }

  pw.Widget _pdfSectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.blue900,
        ),
      ),
    );
  }

  pw.Widget _pdfKeyValueTable(List<List<String>> rows) {
    return pw.TableHelper.fromTextArray(
      border: pw.TableBorder.all(color: PdfColors.grey300),
      cellStyle: const pw.TextStyle(fontSize: 9.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.4),
        1: const pw.FlexColumnWidth(2.6),
      },
      headers: null,
      data: rows,
    );
  }

  String _csvEscape(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}

final exportServiceProvider = Provider<ExportService>((ref) {
  return ExportService(ref.watch(supabaseClientProvider));
});
