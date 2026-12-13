import '../core/constants/app_constants.dart';
import '../models/answer_option.dart';
import '../models/assessment_answer.dart';
import '../models/assessment_submission.dart';
import '../models/attendance_record.dart';
import '../models/concentration.dart';
import '../models/course.dart';
import '../models/instrument.dart';
import '../models/question.dart';
import '../models/respondent.dart';
import '../models/study_program.dart';

/// Raw input bundle for research exports (independent of Supabase client).
class RawExportInput {
  const RawExportInput({
    required this.respondents,
    required this.studyProgramsById,
    required this.concentrationsById,
    required this.instrumentsById,
    required this.submissionsByRespondentId,
    required this.questionsByInstrumentId,
    required this.optionsByInstrumentId,
    required this.answersBySubmissionId,
    required this.semesterStatusesByRespondentId,
    required this.attendanceRecordsByRespondentId,
    required this.coursesById,
    required this.filterDescription,
    required this.exportedAt,
  });

  final List<Respondent> respondents;
  final Map<String, StudyProgram> studyProgramsById;
  final Map<String, Concentration> concentrationsById;
  final Map<String, Instrument> instrumentsById;
  final Map<String, AssessmentSubmission> submissionsByRespondentId;
  final Map<String, List<Question>> questionsByInstrumentId;
  final Map<String, List<AnswerOption>> optionsByInstrumentId;
  final Map<String, List<AssessmentAnswer>> answersBySubmissionId;
  final Map<String, Map<int, AttendanceStatus>> semesterStatusesByRespondentId;
  final Map<String, List<AttendanceRecord>> attendanceRecordsByRespondentId;
  final Map<String, Course> coursesById;
  final String filterDescription;
  final DateTime exportedAt;
}

class ExportSummaryRow {
  const ExportSummaryRow({
    required this.kodeResponden,
    required this.namaLengkap,
    required this.nim,
    required this.kelas,
    required this.programStudi,
    required this.konsentrasi,
    required this.angkatan,
    required this.statusSelfAssessment,
    required this.jumlahSoalTerjawab,
    required this.jumlahSoalDiharapkan,
    required this.persentaseKelengkapanAssessment,
    required this.totalSkorSelfAssessment,
    required this.indeksSelfAssessment0To100,
    required this.ipk,
    required this.statusAbsensi,
    required this.semesterLengkap,
    required this.jumlahMkTercatat,
    required this.rataRataAbsensiSementara,
    required this.rataRataAbsensiFinal,
    required this.tanggalPengumpulan,
    required this.tanggalPenguncianAssessment,
  });

  final String kodeResponden;
  final String namaLengkap;
  final String nim;
  final String kelas;
  final String programStudi;
  final String konsentrasi;
  final int angkatan;
  final String statusSelfAssessment;
  final int jumlahSoalTerjawab;
  final int? jumlahSoalDiharapkan;
  final double? persentaseKelengkapanAssessment;
  final double? totalSkorSelfAssessment;
  final double? indeksSelfAssessment0To100;
  final double? ipk;
  final String statusAbsensi;
  final int semesterLengkap;
  final int jumlahMkTercatat;
  final double? rataRataAbsensiSementara;
  final double? rataRataAbsensiFinal;
  final DateTime tanggalPengumpulan;
  final DateTime? tanggalPenguncianAssessment;
}

class FuzzyDatasetRow {
  const FuzzyDatasetRow({
    required this.kodeResponden,
    required this.nim,
    required this.namaLengkap,
    required this.absensi,
    required this.ipk,
    required this.selfAssessment,
    required this.statusKelayakanData,
    required this.keteranganData,
  });

  final String kodeResponden;
  final String nim;
  final String namaLengkap;
  final double? absensi;
  final double? ipk;
  final double? selfAssessment;
  final String statusKelayakanData; // READY or INCOMPLETE
  final String keteranganData;
}

class ExportAnswerDetailRow {
  const ExportAnswerDetailRow({
    required this.kodeResponden,
    required this.nim,
    required this.namaLengkap,
    required this.instrumentName,
    required this.instrumentVersion,
    required this.questionCode,
    required this.dimensionName,
    required this.questionText,
    required this.originalAnswer,
    required this.effectiveScore,
    required this.isReverseScored,
  });

  final String kodeResponden;
  final String nim;
  final String namaLengkap;
  final String instrumentName;
  final String instrumentVersion;
  final String questionCode;
  final String dimensionName;
  final String questionText;
  final String originalAnswer;
  final double effectiveScore;
  final bool isReverseScored;
}

class ExportAttendanceDetailRow {
  const ExportAttendanceDetailRow({
    required this.kodeResponden,
    required this.nim,
    required this.namaLengkap,
    required this.semester,
    required this.courseId,
    required this.courseName,
    required this.attendanceScore,
  });

  final String kodeResponden;
  final String nim;
  final String namaLengkap;
  final int semester;
  final String courseId;
  final String courseName;
  final double attendanceScore;
}

class PreparedExportBundle {
  const PreparedExportBundle({
    required this.exportedAt,
    required this.filterDescription,
    required this.summaryRows,
    required this.fuzzyRows,
    required this.answerDetailRows,
    required this.attendanceDetailRows,
  });

  final DateTime exportedAt;
  final String filterDescription;
  final List<ExportSummaryRow> summaryRows;
  final List<FuzzyDatasetRow> fuzzyRows;
  final List<ExportAnswerDetailRow> answerDetailRows;
  final List<ExportAttendanceDetailRow> attendanceDetailRows;

  int get respondentCount => summaryRows.length;
  int get readyCount =>
      fuzzyRows.where((r) => r.statusKelayakanData == 'READY').length;
  int get incompleteCount =>
      fuzzyRows.where((r) => r.statusKelayakanData == 'INCOMPLETE').length;
}

/// Normalizes and validates raw Supabase records into consistent export datasets.
class ResearchExportPreparer {
  const ResearchExportPreparer._();

  static PreparedExportBundle prepare(RawExportInput input) {
    final summaryRows = <ExportSummaryRow>[];
    final fuzzyRows = <FuzzyDatasetRow>[];
    final answerDetailRows = <ExportAnswerDetailRow>[];
    final attendanceDetailRows = <ExportAttendanceDetailRow>[];

    for (final respondent in input.respondents) {
      final prodiName =
          input.studyProgramsById[respondent.studyProgramId]?.name ?? '-';
      final concName =
          input.concentrationsById[respondent.concentrationId]?.name ?? '-';

      final submission = input.submissionsByRespondentId[respondent.id];
      final instrument = submission != null
          ? input.instrumentsById[submission.instrumentId]
          : null;

      // -----------------------------------------------------------------------
      // 1. Self Assessment Evaluation (with Historical Integrity)
      // -----------------------------------------------------------------------
      final instQuestions = submission != null
          ? List<Question>.from(
              input.questionsByInstrumentId[submission.instrumentId] ??
                  const [],
            )
          : <Question>[];
      instQuestions.sort((a, b) => a.questionOrder.compareTo(b.questionOrder));

      final instOptions = submission != null
          ? (input.optionsByInstrumentId[submission.instrumentId] ?? const [])
          : const <AnswerOption>[];
      final optionById = {for (final o in instOptions) o.id: o};

      final subAnswers = submission != null
          ? (input.answersBySubmissionId[submission.id] ?? const [])
          : const <AssessmentAnswer>[];
      final answerByQId = {for (final a in subAnswers) a.questionId: a};

      double? minOptScore;
      double? maxOptScore;
      if (instOptions.isNotEmpty) {
        minOptScore =
            instOptions.map((o) => o.scoreValue).reduce((a, b) => a < b ? a : b);
        maxOptScore =
            instOptions.map((o) => o.scoreValue).reduce((a, b) => a > b ? a : b);
      }

      final activeQuestions = instQuestions.where((q) => q.isActive).toList();
      final answeredQuestions =
          instQuestions.where((q) => answerByQId.containsKey(q.id)).toList();

      final isLocked = submission?.isLocked == true;
      final allActiveAnswered = activeQuestions.isNotEmpty &&
          activeQuestions.every((q) => answerByQId.containsKey(q.id));
      final hasDeactivatedAnswered =
          answeredQuestions.any((q) => !q.isActive);

      int? expectedCount;
      bool isAssessmentComplete = false;
      bool hasPostLockMismatch = false;

      if (submission != null) {
        if (isLocked && answeredQuestions.isNotEmpty) {
          if (allActiveAnswered &&
              answeredQuestions.length == activeQuestions.length) {
            // Normal locked submission matching current active question set
            expectedCount = activeQuestions.length;
            isAssessmentComplete = true;
          } else if (allActiveAnswered && hasDeactivatedAnswered) {
            // Backward-compatible historical submission: some questions were
            // deactivated after lock, but all active questions are answered.
            // Preserve the respondent's answered set without invalidating it.
            expectedCount = answeredQuestions.length;
            isAssessmentComplete = true;
          } else {
            // Post-lock mismatch (e.g. new active questions added after lock)
            hasPostLockMismatch = true;
            expectedCount = activeQuestions.length;
            isAssessmentComplete = false;
          }
        } else {
          // DRAFT or empty submission
          expectedCount =
              activeQuestions.isNotEmpty ? activeQuestions.length : null;
          isAssessmentComplete = allActiveAnswered;
        }
      }

      double rawEffectiveSum = 0;
      int validAnsweredCount = 0;

      for (final q in answeredQuestions) {
        final ans = answerByQId[q.id]!;
        final opt = optionById[ans.answerOptionId];
        if (opt != null && minOptScore != null && maxOptScore != null) {
          final effective = q.isReverseScored
              ? (maxOptScore + minOptScore) - opt.scoreValue
              : opt.scoreValue;
          rawEffectiveSum += effective;
          validAnsweredCount++;

          answerDetailRows.add(
            ExportAnswerDetailRow(
              kodeResponden: respondent.respondentCode,
              nim: respondent.nim,
              namaLengkap: respondent.fullName,
              instrumentName: instrument?.name ?? '-',
              instrumentVersion: instrument?.version ?? '-',
              questionCode: q.questionCode,
              dimensionName:
                  (q.dimension != null && q.dimension!.trim().isNotEmpty)
                      ? q.dimension!.trim()
                      : '-',
              questionText: q.questionText,
              originalAnswer: opt.optionLabel,
              effectiveScore: effective,
              isReverseScored: q.isReverseScored,
            ),
          );
        }
      }

      final double? totalSkor = validAnsweredCount > 0 ? rawEffectiveSum : null;
      final double? completionPct =
          (expectedCount != null && expectedCount > 0)
              ? (validAnsweredCount / expectedCount) * 100.0
              : null;

      double? normalizedIndex;
      if (isAssessmentComplete &&
          !hasPostLockMismatch &&
          expectedCount != null &&
          expectedCount > 0 &&
          validAnsweredCount == expectedCount &&
          minOptScore != null &&
          maxOptScore != null) {
        final minTotal = minOptScore * expectedCount;
        final maxTotal = maxOptScore * expectedCount;
        if (maxTotal > minTotal) {
          normalizedIndex =
              ((rawEffectiveSum - minTotal) / (maxTotal - minTotal)) * 100.0;
        }
      }

      // -----------------------------------------------------------------------
      // 2. GPA Evaluation
      // -----------------------------------------------------------------------
      final rawGpa = submission?.gpa;
      final validGpa = (rawGpa != null &&
              rawGpa >= AppConstants.minGpa &&
              rawGpa <= AppConstants.maxGpa)
          ? rawGpa
          : null;

      // -----------------------------------------------------------------------
      // 3. Attendance Evaluation (Semesters 1-4)
      // -----------------------------------------------------------------------
      final semStatuses =
          input.semesterStatusesByRespondentId[respondent.id] ?? const {};
      final records = List<AttendanceRecord>.from(
        input.attendanceRecordsByRespondentId[respondent.id] ?? const [],
      )..sort((a, b) {
          final semCmp = a.semester.compareTo(b.semester);
          if (semCmp != 0) return semCmp;
          final nameA = input.coursesById[a.courseId]?.courseName ?? '';
          final nameB = input.coursesById[b.courseId]?.courseName ?? '';
          return nameA.toLowerCase().compareTo(nameB.toLowerCase());
        });

      final completedSemesters = AppConstants.attendanceSemesters
          .where((s) => semStatuses[s] == AttendanceStatus.complete)
          .length;
      final allFourComplete =
          completedSemesters == AppConstants.attendanceSemesters.length;
      final hasAnyAttendanceState = records.isNotEmpty ||
          semStatuses.values.any((s) => s != AttendanceStatus.notStarted);

      final attendanceStatus = allFourComplete
          ? AttendanceStatus.complete
          : hasAnyAttendanceState
              ? AttendanceStatus.inProgress
              : AttendanceStatus.notStarted;

      final double? provisionalAttendanceAvg = records.isEmpty
          ? null
          : records.fold<double>(0, (sum, r) => sum + r.attendanceScore) /
              records.length;

      // Final attendance average is ONLY populated when all 4 semesters are
      // COMPLETE and at least one course score is recorded.
      final double? finalAttendanceAvg =
          (allFourComplete && records.isNotEmpty)
              ? provisionalAttendanceAvg
              : null;

      for (final r in records) {
        attendanceDetailRows.add(
          ExportAttendanceDetailRow(
            kodeResponden: respondent.respondentCode,
            nim: respondent.nim,
            namaLengkap: respondent.fullName,
            semester: r.semester,
            courseId: r.courseId,
            courseName: input.coursesById[r.courseId]?.courseName ?? '-',
            attendanceScore: r.attendanceScore,
          ),
        );
      }

      // -----------------------------------------------------------------------
      // 4. Assemble Rekap Responden & Fuzzy Tsukamoto Dataset Row
      // -----------------------------------------------------------------------
      summaryRows.add(
        ExportSummaryRow(
          kodeResponden: respondent.respondentCode,
          namaLengkap: respondent.fullName,
          nim: respondent.nim,
          kelas: respondent.classType.dbValue,
          programStudi: prodiName,
          konsentrasi: concName,
          angkatan: respondent.cohortYear,
          statusSelfAssessment:
              submission?.status.dbValue ?? 'BELUM_DIISI',
          jumlahSoalTerjawab: validAnsweredCount,
          jumlahSoalDiharapkan: expectedCount,
          persentaseKelengkapanAssessment: completionPct,
          totalSkorSelfAssessment: totalSkor,
          indeksSelfAssessment0To100: normalizedIndex,
          ipk: validGpa,
          statusAbsensi: attendanceStatus.dbValue,
          semesterLengkap: completedSemesters,
          jumlahMkTercatat: records.length,
          rataRataAbsensiSementara: provisionalAttendanceAvg,
          rataRataAbsensiFinal: finalAttendanceAvg,
          tanggalPengumpulan: respondent.createdAt,
          tanggalPenguncianAssessment: submission?.lockedAt,
        ),
      );

      final missingReasons = <String>[];
      if (finalAttendanceAvg == null) {
        if (records.isEmpty && completedSemesters == 0) {
          missingReasons.add('Absensi belum diisi');
        } else if (!allFourComplete) {
          missingReasons.add(
            'Absensi belum lengkap ($completedSemesters/4 semester COMPLETE)',
          );
        } else {
          missingReasons.add('Absensi belum memiliki skor mata kuliah');
        }
      }
      if (validGpa == null) {
        missingReasons.add('IPK belum diisi / tidak valid');
      }
      if (normalizedIndex == null) {
        if (submission == null || validAnsweredCount == 0) {
          missingReasons.add('Self Assessment belum diisi');
        } else if (hasPostLockMismatch) {
          missingReasons.add(
            'Self Assessment tidak konsisten (set pertanyaan berubah setelah penguncian)',
          );
        } else {
          missingReasons.add(
            'Self Assessment belum lengkap ($validAnsweredCount/${expectedCount ?? 0} butir)',
          );
        }
      }

      final isReady = missingReasons.isEmpty;
      fuzzyRows.add(
        FuzzyDatasetRow(
          kodeResponden: respondent.respondentCode,
          nim: respondent.nim,
          namaLengkap: respondent.fullName,
          absensi: finalAttendanceAvg,
          ipk: validGpa,
          selfAssessment: normalizedIndex,
          statusKelayakanData: isReady ? 'READY' : 'INCOMPLETE',
          keteranganData: isReady
              ? 'Lengkap dan layak untuk pemrosesan Fuzzy Tsukamoto'
              : 'Belum lengkap: ${missingReasons.join('; ')}',
        ),
      );
    }

    return PreparedExportBundle(
      exportedAt: input.exportedAt,
      filterDescription: input.filterDescription,
      summaryRows: summaryRows,
      fuzzyRows: fuzzyRows,
      answerDetailRows: answerDetailRows,
      attendanceDetailRows: attendanceDetailRows,
    );
  }
}
