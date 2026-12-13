import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/constants/app_constants.dart';
import '../models/answer_option.dart';
import '../models/assessment_answer.dart';
import '../models/assessment_submission.dart';
import '../models/attendance_record.dart';
import '../models/course.dart';
import '../models/instrument.dart';
import '../models/question.dart';
import '../models/respondent.dart';

/// Immutable input bundle for building an individual respondent detail PDF.
class RespondentPdfData {
  const RespondentPdfData({
    required this.respondent,
    required this.studyProgramName,
    required this.concentrationName,
    required this.submission,
    required this.instrument,
    required this.questions,
    required this.answerOptions,
    required this.answers,
    required this.semesterStatuses,
    required this.attendanceRecords,
    required this.coursesById,
    required this.generatedAt,
  });

  final Respondent respondent;
  final String studyProgramName;
  final String concentrationName;
  final AssessmentSubmission? submission;
  final Instrument? instrument;
  final List<Question> questions;
  final List<AnswerOption> answerOptions;
  final List<AssessmentAnswer> answers;
  final Map<int, AttendanceStatus> semesterStatuses;
  final List<AttendanceRecord> attendanceRecords;
  final Map<String, Course> coursesById;
  final DateTime generatedAt;
}

class DimensionSummaryRow {
  const DimensionSummaryRow({
    required this.dimensionName,
    required this.answeredCount,
    required this.expectedCount,
    required this.totalEffectiveScore,
    required this.averageScore,
    required this.isComplete,
  });

  final String dimensionName;
  final int answeredCount;
  final int expectedCount;
  final double? totalEffectiveScore;
  final double? averageScore;
  final bool isComplete;

  String get statusLabel {
    if (answeredCount == 0) return 'Belum Diisi';
    if (isComplete) return 'Lengkap ($answeredCount/$expectedCount)';
    return 'Sebagian ($answeredCount/$expectedCount)';
  }
}

class SemesterAttendanceSummaryRow {
  const SemesterAttendanceSummaryRow({
    required this.semester,
    required this.status,
    required this.recordedCourseCount,
    required this.semesterAverage,
  });

  final int semester;
  final AttendanceStatus status;
  final int recordedCourseCount;
  final double? semesterAverage;
}

/// Pure calculation layer for respondent PDF summaries.
/// Preserves existing reverse-scoring and attendance completion rules.
class RespondentPdfCalculations {
  RespondentPdfCalculations._({
    required this.displayQuestions,
    required this.activeQuestionCount,
    required this.answeredCount,
    required this.answeredActiveCount,
    required this.hasPostLockQuestionMismatch,
    required this.answerByQuestionId,
    required this.optionById,
    required this.minOptionScore,
    required this.maxOptionScore,
    required this.totalEffectiveScore,
    required this.normalizedIndex,
    required this.dimensionSummaries,
    required this.semesterSummaries,
    required this.sortedAttendanceRecords,
    required this.allSemestersComplete,
    required this.overallAttendanceStatusLabel,
    required this.provisionalAttendanceAverage,
    required this.finalAttendanceAverage,
  });

  final List<Question> displayQuestions;
  final int activeQuestionCount;
  final int answeredCount;
  final int answeredActiveCount;
  final bool hasPostLockQuestionMismatch;
  final Map<String, AssessmentAnswer> answerByQuestionId;
  final Map<String, AnswerOption> optionById;
  final double? minOptionScore;
  final double? maxOptionScore;
  final double? totalEffectiveScore;
  final double? normalizedIndex;
  final List<DimensionSummaryRow> dimensionSummaries;
  final List<SemesterAttendanceSummaryRow> semesterSummaries;
  final List<AttendanceRecord> sortedAttendanceRecords;
  final bool allSemestersComplete;
  final String overallAttendanceStatusLabel;
  final double? provisionalAttendanceAverage;
  final double? finalAttendanceAverage;

  bool get isAssessmentComplete =>
      activeQuestionCount > 0 &&
      !hasPostLockQuestionMismatch &&
      answeredActiveCount == activeQuestionCount;

  double? effectiveScoreForQuestion(Question q) {
    final ans = answerByQuestionId[q.id];
    final opt = ans != null ? optionById[ans.answerOptionId] : null;
    if (opt == null || minOptionScore == null || maxOptionScore == null) {
      return null;
    }
    return q.isReverseScored
        ? (maxOptionScore! + minOptionScore!) - opt.scoreValue
        : opt.scoreValue;
  }

  factory RespondentPdfCalculations.fromData(RespondentPdfData data) {
    final optionById = {for (final o in data.answerOptions) o.id: o};
    final answerByQuestionId = {for (final a in data.answers) a.questionId: a};

    final activeQuestions =
        data.questions.where((q) => q.isActive).toList();
    // Preserve historical answers on deactivated questions while keeping
    // current active questions visible.
    final displayQuestions = data.questions
        .where((q) => q.isActive || answerByQuestionId.containsKey(q.id))
        .toList();

    double? minOptionScore;
    double? maxOptionScore;
    if (data.answerOptions.isNotEmpty) {
      minOptionScore = data.answerOptions
          .map((o) => o.scoreValue)
          .reduce((a, b) => a < b ? a : b);
      maxOptionScore = data.answerOptions
          .map((o) => o.scoreValue)
          .reduce((a, b) => a > b ? a : b);
    }

    double rawSum = 0;
    int answeredCount = 0;
    int answeredActiveCount = 0;

    for (final q in displayQuestions) {
      final ans = answerByQuestionId[q.id];
      final opt = ans != null ? optionById[ans.answerOptionId] : null;
      if (opt != null && minOptionScore != null && maxOptionScore != null) {
        final effective = q.isReverseScored
            ? (maxOptionScore + minOptionScore) - opt.scoreValue
            : opt.scoreValue;
        rawSum += effective;
        answeredCount++;
        if (q.isActive) {
          answeredActiveCount++;
        }
      }
    }

    final isLocked = data.submission?.isLocked == true;
    final hasPostLockQuestionMismatch = isLocked &&
        answeredCount > 0 &&
        (answeredActiveCount != activeQuestions.length ||
            answeredCount != activeQuestions.length);

    final double? totalEffectiveScore = answeredCount > 0 ? rawSum : null;

    double? normalizedIndex;
    if (!hasPostLockQuestionMismatch &&
        activeQuestions.isNotEmpty &&
        answeredActiveCount == activeQuestions.length &&
        minOptionScore != null &&
        maxOptionScore != null) {
      final minTotal = minOptionScore * activeQuestions.length;
      final maxTotal = maxOptionScore * activeQuestions.length;
      if (maxTotal > minTotal) {
        normalizedIndex = ((rawSum - minTotal) / (maxTotal - minTotal)) * 100;
      }
    }

    // Dimension-level summary
    final dimensionGroups = <String, List<Question>>{};
    for (final q in displayQuestions) {
      final dimName = (q.dimension != null && q.dimension!.trim().isNotEmpty)
          ? q.dimension!.trim()
          : 'Umum / Tanpa Dimensi';
      dimensionGroups.putIfAbsent(dimName, () => []).add(q);
    }

    final dimensionSummaries = <DimensionSummaryRow>[];
    for (final entry in dimensionGroups.entries) {
      final groupQuestions = entry.value;
      final activeInDim = groupQuestions.where((q) => q.isActive).length;
      final expectedInDim =
          hasPostLockQuestionMismatch ? groupQuestions.length : activeInDim;

      double dimSum = 0;
      int dimAnswered = 0;
      for (final q in groupQuestions) {
        final ans = answerByQuestionId[q.id];
        final opt = ans != null ? optionById[ans.answerOptionId] : null;
        if (opt != null && minOptionScore != null && maxOptionScore != null) {
          final effective = q.isReverseScored
              ? (maxOptionScore + minOptionScore) - opt.scoreValue
              : opt.scoreValue;
          dimSum += effective;
          dimAnswered++;
        }
      }

      dimensionSummaries.add(
        DimensionSummaryRow(
          dimensionName: entry.key,
          answeredCount: dimAnswered,
          expectedCount: expectedInDim,
          totalEffectiveScore: dimAnswered > 0 ? dimSum : null,
          averageScore: dimAnswered > 0 ? dimSum / dimAnswered : null,
          isComplete: expectedInDim > 0 && dimAnswered == expectedInDim,
        ),
      );
    }

    // Attendance summaries
    final sortedRecords = List<AttendanceRecord>.from(data.attendanceRecords)
      ..sort((a, b) {
        final semCmp = a.semester.compareTo(b.semester);
        if (semCmp != 0) return semCmp;
        final nameA = data.coursesById[a.courseId]?.courseName ?? '';
        final nameB = data.coursesById[b.courseId]?.courseName ?? '';
        return nameA.toLowerCase().compareTo(nameB.toLowerCase());
      });

    final semesterSummaries = <SemesterAttendanceSummaryRow>[];
    for (final sem in AppConstants.attendanceSemesters) {
      final semRecords =
          sortedRecords.where((r) => r.semester == sem).toList();
      final status =
          data.semesterStatuses[sem] ?? AttendanceStatus.notStarted;
      final avg = semRecords.isEmpty
          ? null
          : semRecords.fold<double>(0, (s, r) => s + r.attendanceScore) /
              semRecords.length;
      semesterSummaries.add(
        SemesterAttendanceSummaryRow(
          semester: sem,
          status: status,
          recordedCourseCount: semRecords.length,
          semesterAverage: avg,
        ),
      );
    }

    final allSemComplete = AppConstants.attendanceSemesters.every(
      (s) => data.semesterStatuses[s] == AttendanceStatus.complete,
    );
    final anyProgress = data.semesterStatuses.values
            .any((s) => s != AttendanceStatus.notStarted) ||
        sortedRecords.isNotEmpty;

    final overallAttendanceLabel = allSemComplete
        ? 'LENGKAP (4/4 Semester)'
        : anyProgress
            ? 'SEBAGIAN (Belum Lengkap)'
            : 'BELUM DIISI';

    final overallAvg = sortedRecords.isEmpty
        ? null
        : sortedRecords.fold<double>(0, (s, r) => s + r.attendanceScore) /
            sortedRecords.length;

    return RespondentPdfCalculations._(
      displayQuestions: displayQuestions,
      activeQuestionCount: activeQuestions.length,
      answeredCount: answeredCount,
      answeredActiveCount: answeredActiveCount,
      hasPostLockQuestionMismatch: hasPostLockQuestionMismatch,
      answerByQuestionId: answerByQuestionId,
      optionById: optionById,
      minOptionScore: minOptionScore,
      maxOptionScore: maxOptionScore,
      totalEffectiveScore: totalEffectiveScore,
      normalizedIndex: normalizedIndex,
      dimensionSummaries: dimensionSummaries,
      semesterSummaries: semesterSummaries,
      sortedAttendanceRecords: sortedRecords,
      allSemestersComplete: allSemComplete,
      overallAttendanceStatusLabel: overallAttendanceLabel,
      provisionalAttendanceAverage: !allSemComplete ? overallAvg : null,
      finalAttendanceAverage: allSemComplete ? overallAvg : null,
    );
  }
}

/// Pure PDF document generator for an individual respondent detail report.
class RespondentPdfBuilder {
  const RespondentPdfBuilder._();

  static const _amberDark = PdfColor.fromInt(0xFFB45309);
  static const _amberTint = PdfColor.fromInt(0xFFFEF3C7);
  static const _amberSoft = PdfColor.fromInt(0xFFFFFBEB);
  static const _zebraGrey = PdfColor.fromInt(0xFFF9FAFB);
  static const _borderGrey = PdfColor.fromInt(0xFFD1D5DB);
  static const _textDark = PdfColor.fromInt(0xFF111827);
  static const _textMuted = PdfColor.fromInt(0xFF4B5563);

  static Future<Uint8List> buildPdfBytes(
    RespondentPdfData data, {
    pw.Font? regularFont,
    pw.Font? boldFont,
  }) async {
    final regular = regularFont ??
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final bold = boldFont ??
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));

    final calc = RespondentPdfCalculations.fromData(data);
    final timestamp = DateFormat('dd MMM yyyy, HH:mm').format(data.generatedAt);
    final lockedAtText = data.submission?.lockedAt != null
        ? DateFormat('dd MMM yyyy, HH:mm')
            .format(data.submission!.lockedAt!.toLocal())
        : '-';

    final doc = pw.Document(
      title: 'Laporan Detail Responden - ${data.respondent.respondentCode}',
      author: 'AkademikQ',
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 32),
        header: (context) => _buildPageHeader(
          respondentCode: data.respondent.respondentCode,
          timestamp: timestamp,
        ),
        footer: (context) => _buildPageFooter(
          respondentCode: data.respondent.respondentCode,
          pageNumber: context.pageNumber,
          pagesCount: context.pagesCount,
        ),
        build: (context) => [
          _buildSectionTitle('1. Identitas Responden'),
          _buildKeyValueTable([
            ['Kode Responden', data.respondent.respondentCode],
            ['Nama Lengkap', data.respondent.fullName],
            ['NIM', data.respondent.nim],
            ['Kelas', data.respondent.classType.dbValue],
            ['Program Studi', data.studyProgramName],
            ['Konsentrasi', data.concentrationName],
            ['Angkatan', '${data.respondent.cohortYear}'],
            [
              'Persetujuan Responden',
              data.respondent.consentObtained
                  ? 'Diperoleh'
                  : 'Belum Diperoleh',
            ],
          ]),
          pw.SizedBox(height: 14),
          _buildSectionTitle('2. Ringkasan Akademik & Self Assessment'),
          _buildKeyValueTable([
            [
              'Instrumen & Versi',
              data.instrument != null
                  ? '${data.instrument!.name} (v${data.instrument!.version})'
                  : '-',
            ],
            [
              'Status Submission',
              data.submission?.status.dbValue ?? 'BELUM DIISI',
            ],
            ['Waktu Penguncian', lockedAtText],
            [
              'IPK',
              data.submission?.gpa != null
                  ? data.submission!.gpa!.toStringAsFixed(2)
                  : '-',
            ],
            [
              'Total Skor Efektif Self Assessment',
              _formatTotalScore(calc),
            ],
            [
              'Indeks Self Assessment (0–100)',
              _formatNormalizedIndex(calc),
            ],
            [
              'Status Absensi (Sem 1–4)',
              calc.overallAttendanceStatusLabel,
            ],
            [
              calc.allSemestersComplete
                  ? 'Rata-rata Absensi Final'
                  : 'Rata-rata Absensi Sementara',
              _formatOverallAttendance(calc),
            ],
          ]),
          if (calc.hasPostLockQuestionMismatch) ...[
            pw.SizedBox(height: 6),
            _buildNoticeBox(
              'Catatan Metodologis: Daftar pertanyaan aktif instrumen berubah setelah submission ini dikunci, '
              'sehingga indeks 0–100 tidak dihitung ulang secara sepihak. Jawaban historis tetap ditampilkan.',
            ),
          ],
          pw.SizedBox(height: 14),
          _buildSectionTitle('3. Ringkasan Skor per Dimensi Self Assessment'),
          if (calc.dimensionSummaries.isEmpty)
            _buildMutedNote('Belum ada instrumen atau pertanyaan Self Assessment.')
          else ...[
            pw.TableHelper.fromTextArray(
              headerCount: 1,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _amberDark,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5, color: _textDark),
              headerDecoration: const pw.BoxDecoration(color: _amberTint),
              oddRowDecoration: const pw.BoxDecoration(color: _zebraGrey),
              border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.6),
                1: const pw.FlexColumnWidth(1.2),
                2: const pw.FixedColumnWidth(56),
                3: const pw.FixedColumnWidth(58),
              },
              headers: ['Dimensi', 'Status', 'Total Skor', 'Rata-rata'],
              data: calc.dimensionSummaries.map((d) {
                return [
                  d.dimensionName,
                  d.statusLabel,
                  d.totalEffectiveScore != null
                      ? _formatScore(d.totalEffectiveScore!)
                      : '-',
                  d.averageScore != null
                      ? d.averageScore!.toStringAsFixed(2)
                      : '-',
                ];
              }).toList(),
            ),
            if (calc.dimensionSummaries.any((d) => !d.isComplete)) ...[
              pw.SizedBox(height: 4),
              _buildMutedNote(
                'Catatan: Dimensi berstatus Sebagian/Belum Diisi bersifat sementara dan bukan skor akhir.',
              ),
            ],
          ],
          pw.SizedBox(height: 14),
          _buildSectionTitle('4. Rincian Pertanyaan & Jawaban Self Assessment'),
          if (calc.displayQuestions.isEmpty)
            _buildMutedNote('Belum ada data pertanyaan atau jawaban Self Assessment.')
          else
            pw.TableHelper.fromTextArray(
              headerCount: 1,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _amberDark,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8, color: _textDark),
              headerDecoration: const pw.BoxDecoration(color: _amberTint),
              oddRowDecoration: const pw.BoxDecoration(color: _zebraGrey),
              border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 4.5,
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(22),
                1: const pw.FixedColumnWidth(40),
                2: const pw.FlexColumnWidth(2.6),
                3: const pw.FlexColumnWidth(1.3),
                4: const pw.FixedColumnWidth(32),
              },
              headers: ['No', 'Kode', 'Pertanyaan & Dimensi', 'Jawaban', 'Skor'],
              data: calc.displayQuestions.asMap().entries.map((entry) {
                final q = entry.value;
                final ans = calc.answerByQuestionId[q.id];
                final opt =
                    ans != null ? calc.optionById[ans.answerOptionId] : null;
                final score = calc.effectiveScoreForQuestion(q);

                final flags = <String>[
                  if (q.dimension != null && q.dimension!.trim().isNotEmpty)
                    'Dimensi: ${q.dimension!.trim()}',
                  if (q.isReverseScored) 'Reverse-scored',
                  if (!q.isActive) 'Nonaktif (Historis)',
                ];
                final qText = flags.isEmpty
                    ? q.questionText
                    : '${q.questionText}\n[${flags.join(' • ')}]';

                return [
                  '${entry.key + 1}',
                  q.questionCode,
                  qText,
                  opt?.optionLabel ?? 'Belum dijawab',
                  score != null ? _formatScore(score) : '-',
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 14),
          _buildSectionTitle('5. Rincian Absensi Mahasiswa (Semester 1–4)'),
          pw.TableHelper.fromTextArray(
            headerCount: 1,
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _amberDark,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.5, color: _textDark),
            headerDecoration: const pw.BoxDecoration(color: _amberTint),
            oddRowDecoration: const pw.BoxDecoration(color: _zebraGrey),
            border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.2),
              1: const pw.FlexColumnWidth(1.5),
              2: const pw.FixedColumnWidth(70),
              3: const pw.FixedColumnWidth(80),
            },
            headers: [
              'Semester',
              'Status Kelengkapan',
              'Jumlah MK',
              'Rata-rata Sem',
            ],
            data: calc.semesterSummaries.map((s) {
              return [
                'Semester ${s.semester}',
                s.status.label,
                '${s.recordedCourseCount}',
                s.semesterAverage != null
                    ? s.semesterAverage!.toStringAsFixed(2)
                    : '-',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 10),
          if (calc.sortedAttendanceRecords.isEmpty)
            _buildMutedNote('Belum ada skor mata kuliah tercatat.')
          else
            pw.TableHelper.fromTextArray(
              headerCount: 1,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _amberDark,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5, color: _textDark),
              headerDecoration: const pw.BoxDecoration(color: _amberTint),
              oddRowDecoration: const pw.BoxDecoration(color: _zebraGrey),
              border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 4.5,
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(40),
                1: const pw.FlexColumnWidth(3.2),
                2: const pw.FixedColumnWidth(68),
              },
              headers: ['Sem', 'Mata Kuliah', 'Skor Absensi'],
              data: calc.sortedAttendanceRecords.map((r) {
                final courseName =
                    data.coursesById[r.courseId]?.courseName ?? '-';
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

    return doc.save();
  }

  static pw.Widget _buildPageHeader({
    required String respondentCode,
    required String timestamp,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _amberDark, width: 1.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'AkademikQ — Laporan Data Penelitian Responden',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: _amberDark,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Laporan Pengumpulan Data Wawancara (Bukan Hasil Keputusan Akhir)',
                style: const pw.TextStyle(fontSize: 8, color: _textMuted),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'ID: $respondentCode',
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _textDark,
                ),
              ),
              pw.Text(
                'Dicetak: $timestamp',
                style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPageFooter({
    required String respondentCode,
    required int pageNumber,
    required int pagesCount,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: _borderGrey, width: 0.6),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Dokumen Internal Penelitian — Data Akademik Bersifat Rahasia ($respondentCode)',
            style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
          ),
          pw.Text(
            'Halaman $pageNumber dari $pagesCount',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionTitle(String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const pw.BoxDecoration(
        color: _amberSoft,
        border: pw.Border(
          left: pw.BorderSide(color: _amberDark, width: 3),
        ),
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 10.5,
          fontWeight: pw.FontWeight.bold,
          color: _amberDark,
        ),
      ),
    );
  }

  static pw.Widget _buildKeyValueTable(List<List<String>> rows) {
    return pw.TableHelper.fromTextArray(
      headerCount: 0,
      border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
      oddRowDecoration: const pw.BoxDecoration(color: _zebraGrey),
      cellStyle: const pw.TextStyle(fontSize: 9, color: _textDark),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 4.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.5),
        1: const pw.FlexColumnWidth(2.5),
      },
      headers: null,
      data: rows,
    );
  }

  static pw.Widget _buildNoticeBox(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _amberSoft,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _amberTint, width: 0.8),
      ),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontSize: 8, color: _textMuted),
      ),
    );
  }

  static pw.Widget _buildMutedNote(String text) {
    return pw.Text(
      text,
      style: const pw.TextStyle(fontSize: 8.5, color: _textMuted),
    );
  }

  static String _formatScore(double value) {
    return value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  static String _formatTotalScore(RespondentPdfCalculations calc) {
    if (calc.totalEffectiveScore == null) return '-';
    final formatted = _formatScore(calc.totalEffectiveScore!);
    if (calc.isAssessmentComplete) return formatted;
    return '$formatted (Sementara: ${calc.answeredCount}/${calc.activeQuestionCount} butir)';
  }

  static String _formatNormalizedIndex(RespondentPdfCalculations calc) {
    if (calc.normalizedIndex != null) {
      return calc.normalizedIndex!.toStringAsFixed(2);
    }
    if (calc.hasPostLockQuestionMismatch) {
      return 'Tidak dihitung (set pertanyaan berubah)';
    }
    if (calc.answeredCount > 0) {
      return 'Belum lengkap';
    }
    return '-';
  }

  static String _formatOverallAttendance(RespondentPdfCalculations calc) {
    final avg = calc.allSemestersComplete
        ? calc.finalAttendanceAverage
        : calc.provisionalAttendanceAverage;
    if (avg == null) return '-';
    return avg.toStringAsFixed(2);
  }
}
