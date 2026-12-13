import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:akademikq/core/constants/app_constants.dart';
import 'package:akademikq/models/answer_option.dart';
import 'package:akademikq/models/assessment_answer.dart';
import 'package:akademikq/models/assessment_submission.dart';
import 'package:akademikq/models/attendance_record.dart';
import 'package:akademikq/models/course.dart';
import 'package:akademikq/models/instrument.dart';
import 'package:akademikq/models/question.dart';
import 'package:akademikq/models/respondent.dart';
import 'package:akademikq/services/respondent_pdf_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late pw.Font regularFont;
  late pw.Font boldFont;

  setUpAll(() async {
    final regBytes =
        await File('assets/fonts/Roboto-Regular.ttf').readAsBytes();
    final boldBytes = await File('assets/fonts/Roboto-Bold.ttf').readAsBytes();
    regularFont = pw.Font.ttf(ByteData.sublistView(regBytes));
    boldFont = pw.Font.ttf(ByteData.sublistView(boldBytes));
  });

  final now = DateTime(2026, 12, 13, 9, 30);

  Respondent makeRespondent({bool consent = true}) => Respondent(
        id: 'resp-1',
        respondentCode: 'RSP-2026-0001',
        fullName: 'Rinda Danar Madanti',
        nim: '2023101001',
        classType: ClassType.reguler,
        studyProgramId: 'prodi-1',
        concentrationId: 'conc-1',
        cohortYear: 2023,
        consentObtained: consent,
        createdAt: now,
        updatedAt: now,
      );

  Instrument makeInstrument() => Instrument(
        id: 'inst-1',
        name: 'Kuesioner Self-Assessment Akademik (TIASS)',
        version: '1.0',
        scaleType: 'Likert',
        scaleCount: 4,
        isActive: true,
        createdAt: now,
      );

  List<AnswerOption> makeOptions() => [
        AnswerOption(
          id: 'opt-1',
          instrumentId: 'inst-1',
          optionLabel: 'STS (Sangat Tidak Sesuai)',
          scoreValue: 1,
          optionOrder: 1,
          createdAt: now,
        ),
        AnswerOption(
          id: 'opt-2',
          instrumentId: 'inst-1',
          optionLabel: 'TS (Tidak Sesuai)',
          scoreValue: 2,
          optionOrder: 2,
          createdAt: now,
        ),
        AnswerOption(
          id: 'opt-3',
          instrumentId: 'inst-1',
          optionLabel: 'S (Sesuai)',
          scoreValue: 3,
          optionOrder: 3,
          createdAt: now,
        ),
        AnswerOption(
          id: 'opt-4',
          instrumentId: 'inst-1',
          optionLabel: 'SS (Sangat Sesuai)',
          scoreValue: 4,
          optionOrder: 4,
          createdAt: now,
        ),
      ];

  group('RespondentPdfCalculations & Builder', () {
    test('1 & 7. Complete respondent data with all 4 semesters complete',
        () async {
      final options = makeOptions();
      final questions = [
        Question(
          id: 'q1',
          instrumentId: 'inst-1',
          questionCode: 'D1-01',
          questionText: 'Pertanyaan satu',
          dimension: 'Dimensi 1',
          questionOrder: 1,
          isReverseScored: false,
          isActive: true,
          createdAt: now,
        ),
        Question(
          id: 'q2',
          instrumentId: 'inst-1',
          questionCode: 'D1-02',
          questionText: 'Pertanyaan dua',
          dimension: 'Dimensi 1',
          questionOrder: 2,
          isReverseScored: false,
          isActive: true,
          createdAt: now,
        ),
      ];
      final answers = [
        AssessmentAnswer(
          id: 'a1',
          submissionId: 'sub-1',
          questionId: 'q1',
          instrumentId: 'inst-1',
          answerOptionId: 'opt-4', // 4
          createdAt: now,
        ),
        AssessmentAnswer(
          id: 'a2',
          submissionId: 'sub-1',
          questionId: 'q2',
          instrumentId: 'inst-1',
          answerOptionId: 'opt-3', // 3
          createdAt: now,
        ),
      ];
      final courses = {
        'c1': Course(
          id: 'c1',
          studyProgramId: 'prodi-1',
          concentrationId: 'conc-1',
          cohortYear: 2023,
          semester: 2,
          courseName: 'Struktur Data',
          normalizedName: 'struktur data',
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        'c2': Course(
          id: 'c2',
          studyProgramId: 'prodi-1',
          concentrationId: 'conc-1',
          cohortYear: 2023,
          semester: 1,
          courseName: 'Bahasa Inggris',
          normalizedName: 'bahasa inggris',
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
      };
      final records = [
        AttendanceRecord(
          id: 'r1',
          respondentId: 'resp-1',
          courseId: 'c1',
          studyProgramId: 'prodi-1',
          concentrationId: 'conc-1',
          cohortYear: 2023,
          semester: 2,
          attendanceScore: 90,
          createdAt: now,
          updatedAt: now,
        ),
        AttendanceRecord(
          id: 'r2',
          respondentId: 'resp-1',
          courseId: 'c2',
          studyProgramId: 'prodi-1',
          concentrationId: 'conc-1',
          cohortYear: 2023,
          semester: 1,
          attendanceScore: 100,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final data = RespondentPdfData(
        respondent: makeRespondent(),
        studyProgramName: 'Teknik Informatika',
        concentrationName: 'Software Engineer',
        submission: AssessmentSubmission(
          id: 'sub-1',
          respondentId: 'resp-1',
          instrumentId: 'inst-1',
          gpa: 3.85,
          status: AssessmentStatus.locked,
          lockedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
        instrument: makeInstrument(),
        questions: questions,
        answerOptions: options,
        answers: answers,
        semesterStatuses: {
          1: AttendanceStatus.complete,
          2: AttendanceStatus.complete,
          3: AttendanceStatus.complete,
          4: AttendanceStatus.complete,
        },
        attendanceRecords: records,
        coursesById: courses,
        generatedAt: now,
      );

      final calc = RespondentPdfCalculations.fromData(data);
      expect(calc.totalEffectiveScore, 7);
      // minTotal = 2, maxTotal = 8 -> (7 - 2) / (8 - 2) * 100 = 83.333...
      expect(calc.normalizedIndex, closeTo(83.33, 0.01));
      expect(calc.allSemestersComplete, isTrue);
      expect(calc.finalAttendanceAverage, 95.0);
      expect(calc.provisionalAttendanceAverage, isNull);
      // Sorted by semester ascending
      expect(calc.sortedAttendanceRecords.first.semester, 1);

      final bytes = await RespondentPdfBuilder.buildPdfBytes(
        data,
        regularFont: regularFont,
        boldFont: boldFont,
      );
      expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
    });

    test('2 & 3. Partial Self Assessment and missing IPK/attendance never 0',
        () async {
      final options = makeOptions();
      final questions = [
        Question(
          id: 'q1',
          instrumentId: 'inst-1',
          questionCode: 'D1-01',
          questionText: 'Pertanyaan 1',
          dimension: 'Dimensi 1',
          questionOrder: 1,
          isReverseScored: false,
          isActive: true,
          createdAt: now,
        ),
        Question(
          id: 'q2',
          instrumentId: 'inst-1',
          questionCode: 'D2-01',
          questionText: 'Pertanyaan 2',
          dimension: 'Dimensi 2',
          questionOrder: 2,
          isReverseScored: false,
          isActive: true,
          createdAt: now,
        ),
      ];
      final data = RespondentPdfData(
        respondent: makeRespondent(consent: false),
        studyProgramName: 'Teknik Informatika',
        concentrationName: 'SE',
        submission: AssessmentSubmission(
          id: 'sub-1',
          respondentId: 'resp-1',
          instrumentId: 'inst-1',
          gpa: null,
          status: AssessmentStatus.draft,
          createdAt: now,
          updatedAt: now,
        ),
        instrument: makeInstrument(),
        questions: questions,
        answerOptions: options,
        answers: [
          AssessmentAnswer(
            id: 'a1',
            submissionId: 'sub-1',
            questionId: 'q1',
            instrumentId: 'inst-1',
            answerOptionId: 'opt-2',
            createdAt: now,
          ),
        ],
        semesterStatuses: const {},
        attendanceRecords: const [],
        coursesById: const {},
        generatedAt: now,
      );

      final calc = RespondentPdfCalculations.fromData(data);
      expect(calc.isAssessmentComplete, isFalse);
      expect(calc.normalizedIndex, isNull);
      expect(calc.dimensionSummaries[0].isComplete, isTrue);
      expect(calc.dimensionSummaries[1].isComplete, isFalse);
      expect(calc.dimensionSummaries[1].totalEffectiveScore, isNull);
      expect(calc.dimensionSummaries[1].averageScore, isNull);
      expect(calc.finalAttendanceAverage, isNull);
      expect(calc.provisionalAttendanceAverage, isNull);
      expect(calc.semesterSummaries.every((s) => s.semesterAverage == null), isTrue);

      final bytes = await RespondentPdfBuilder.buildPdfBytes(
        data,
        regularFont: regularFont,
        boldFont: boldFont,
      );
      expect(bytes.length, greaterThan(1000));
    });

    test('4. Reverse-scored question calculation is preserved', () {
      final options = makeOptions();
      final q = Question(
        id: 'q-rev',
        instrumentId: 'inst-1',
        questionCode: 'REV-1',
        questionText: 'Reverse item',
        dimension: 'Dimensi 1',
        questionOrder: 1,
        isReverseScored: true,
        isActive: true,
        createdAt: now,
      );
      final data = RespondentPdfData(
        respondent: makeRespondent(),
        studyProgramName: 'TI',
        concentrationName: 'SE',
        submission: AssessmentSubmission(
          id: 'sub-1',
          respondentId: 'resp-1',
          instrumentId: 'inst-1',
          gpa: 3.5,
          status: AssessmentStatus.locked,
          lockedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
        instrument: makeInstrument(),
        questions: [q],
        answerOptions: options,
        answers: [
          AssessmentAnswer(
            id: 'a1',
            submissionId: 'sub-1',
            questionId: 'q-rev',
            instrumentId: 'inst-1',
            answerOptionId: 'opt-1', // raw=1 -> reversed=(4+1)-1 = 4
            createdAt: now,
          ),
        ],
        semesterStatuses: const {},
        attendanceRecords: const [],
        coursesById: const {},
        generatedAt: now,
      );

      final calc = RespondentPdfCalculations.fromData(data);
      expect(calc.effectiveScoreForQuestion(q), 4.0);
      expect(calc.totalEffectiveScore, 4.0);
      expect(calc.normalizedIndex, 100.0);
    });

    test('5. Inactive unused questions ignored; historical inactive preserved',
        () {
      final options = makeOptions();
      final activeQ = Question(
        id: 'q1',
        instrumentId: 'inst-1',
        questionCode: 'Q1',
        questionText: 'Active question',
        dimension: 'Dim 1',
        questionOrder: 1,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );
      final unusedInactiveQ = Question(
        id: 'q2',
        instrumentId: 'inst-1',
        questionCode: 'Q2',
        questionText: 'Unused inactive question',
        dimension: 'Dim 1',
        questionOrder: 2,
        isReverseScored: false,
        isActive: false,
        createdAt: now,
      );
      final answeredInactiveQ = Question(
        id: 'q3',
        instrumentId: 'inst-1',
        questionCode: 'Q3',
        questionText: 'Historical answered inactive question',
        dimension: 'Dim 1',
        questionOrder: 3,
        isReverseScored: false,
        isActive: false,
        createdAt: now,
      );

      // Case A: only unused inactive question exists
      final dataA = RespondentPdfData(
        respondent: makeRespondent(),
        studyProgramName: 'TI',
        concentrationName: 'SE',
        submission: AssessmentSubmission(
          id: 'sub-1',
          respondentId: 'resp-1',
          instrumentId: 'inst-1',
          gpa: 3.5,
          status: AssessmentStatus.locked,
          lockedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
        instrument: makeInstrument(),
        questions: [activeQ, unusedInactiveQ],
        answerOptions: options,
        answers: [
          AssessmentAnswer(
            id: 'a1',
            submissionId: 'sub-1',
            questionId: 'q1',
            instrumentId: 'inst-1',
            answerOptionId: 'opt-4',
            createdAt: now,
          ),
        ],
        semesterStatuses: const {},
        attendanceRecords: const [],
        coursesById: const {},
        generatedAt: now,
      );
      final calcA = RespondentPdfCalculations.fromData(dataA);
      expect(calcA.displayQuestions.length, 1);
      expect(calcA.hasPostLockQuestionMismatch, isFalse);
      expect(calcA.normalizedIndex, 100.0);

      // Case B: historical inactive question was answered
      final dataB = RespondentPdfData(
        respondent: makeRespondent(),
        studyProgramName: 'TI',
        concentrationName: 'SE',
        submission: dataA.submission,
        instrument: makeInstrument(),
        questions: [activeQ, answeredInactiveQ],
        answerOptions: options,
        answers: [
          ...dataA.answers,
          AssessmentAnswer(
            id: 'a3',
            submissionId: 'sub-1',
            questionId: 'q3',
            instrumentId: 'inst-1',
            answerOptionId: 'opt-2',
            createdAt: now,
          ),
        ],
        semesterStatuses: const {},
        attendanceRecords: const [],
        coursesById: const {},
        generatedAt: now,
      );
      final calcB = RespondentPdfCalculations.fromData(dataB);
      expect(calcB.displayQuestions.length, 2);
      expect(calcB.hasPostLockQuestionMismatch, isTrue);
      expect(calcB.normalizedIndex, isNull);
    });

    test('6. Incomplete attendance semesters keep provisional vs final separate',
        () {
      final course = Course(
        id: 'c1',
        studyProgramId: 'prodi-1',
        concentrationId: 'conc-1',
        cohortYear: 2023,
        semester: 1,
        courseName: 'Algoritma',
        normalizedName: 'algoritma',
        isActive: true,
        createdAt: now,
        updatedAt: now,
      );
      final data = RespondentPdfData(
        respondent: makeRespondent(),
        studyProgramName: 'TI',
        concentrationName: 'SE',
        submission: null,
        instrument: null,
        questions: const [],
        answerOptions: const [],
        answers: const [],
        semesterStatuses: {
          1: AttendanceStatus.complete,
          2: AttendanceStatus.inProgress,
          3: AttendanceStatus.notStarted,
          4: AttendanceStatus.notStarted,
        },
        attendanceRecords: [
          AttendanceRecord(
            id: 'r1',
            respondentId: 'resp-1',
            courseId: 'c1',
            studyProgramId: 'prodi-1',
            concentrationId: 'conc-1',
            cohortYear: 2023,
            semester: 1,
            attendanceScore: 88,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        coursesById: {'c1': course},
        generatedAt: now,
      );

      final calc = RespondentPdfCalculations.fromData(data);
      expect(calc.allSemestersComplete, isFalse);
      expect(calc.finalAttendanceAverage, isNull);
      expect(calc.provisionalAttendanceAverage, 88.0);
    });

    test('8. Multi-page PDF with 16 questions, Indonesian text, and 28 courses',
        () async {
      final options = makeOptions();
      final questions = List.generate(16, (i) {
        final dim = 'Dimensi ${(i ~/ 4) + 1}: Keseimbangan Kuliah & Pribadi';
        return Question(
          id: 'q-$i',
          instrumentId: 'inst-1',
          questionCode: 'D${(i ~/ 4) + 1}-${(i + 1).toString().padLeft(2, '0')}',
          questionText:
              'Saya mampu mengelola waktu belajar mandiri, tugas perkuliahan, dan aktivitas organisasi — termasuk menjaga konsistensi kehadiran pada semester ${i % 4 + 1}.',
          dimension: dim,
          questionOrder: i + 1,
          isReverseScored: false,
          isActive: true,
          createdAt: now,
        );
      });
      final answers = List.generate(
        16,
        (i) => AssessmentAnswer(
          id: 'a-$i',
          submissionId: 'sub-1',
          questionId: 'q-$i',
          instrumentId: 'inst-1',
          answerOptionId: options[i % 4].id,
          createdAt: now,
        ),
      );

      final courses = <String, Course>{};
      final records = <AttendanceRecord>[];
      for (int i = 0; i < 28; i++) {
        final sem = (i ~/ 7) + 1;
        final cid = 'c-$i';
        courses[cid] = Course(
          id: cid,
          studyProgramId: 'prodi-1',
          concentrationId: 'conc-1',
          cohortYear: 2023,
          semester: sem,
          courseName: 'Mata Kuliah Akademik ${i + 1} (Semester $sem)',
          normalizedName: 'mata kuliah akademik ${i + 1} (semester $sem)',
          isActive: true,
          createdAt: now,
          updatedAt: now,
        );
        records.add(
          AttendanceRecord(
            id: 'rec-$i',
            respondentId: 'resp-1',
            courseId: cid,
            studyProgramId: 'prodi-1',
            concentrationId: 'conc-1',
            cohortYear: 2023,
            semester: sem,
            attendanceScore: 85 + (i % 15).toDouble(),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      final data = RespondentPdfData(
        respondent: makeRespondent(),
        studyProgramName: 'Teknik Informatika',
        concentrationName: 'Software Engineer',
        submission: AssessmentSubmission(
          id: 'sub-1',
          respondentId: 'resp-1',
          instrumentId: 'inst-1',
          gpa: 3.72,
          status: AssessmentStatus.locked,
          lockedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
        instrument: makeInstrument(),
        questions: questions,
        answerOptions: options,
        answers: answers,
        semesterStatuses: {
          1: AttendanceStatus.complete,
          2: AttendanceStatus.complete,
          3: AttendanceStatus.complete,
          4: AttendanceStatus.complete,
        },
        attendanceRecords: records,
        coursesById: courses,
        generatedAt: now,
      );

      final bytes = await RespondentPdfBuilder.buildPdfBytes(
        data,
        regularFont: regularFont,
        boldFont: boldFont,
      );

      final header = utf8.decode(bytes.take(5).toList());
      expect(header, '%PDF-');
      // Multi-page PDF should contain multiple /Type /Page objects
      final rawLatin = latin1.decode(bytes, allowInvalid: true);
      final pageMatches = RegExp(r'/Type\s*/Page\b').allMatches(rawLatin);
      expect(pageMatches.length, greaterThan(1));
    });
  });
}
