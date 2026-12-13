import 'dart:convert';
import 'dart:io';

import 'package:akademikq/core/constants/app_constants.dart';
import 'package:akademikq/models/answer_option.dart';
import 'package:akademikq/models/assessment_answer.dart';
import 'package:akademikq/models/assessment_submission.dart';
import 'package:akademikq/models/attendance_record.dart';
import 'package:akademikq/models/concentration.dart';
import 'package:akademikq/models/course.dart';
import 'package:akademikq/models/instrument.dart';
import 'package:akademikq/models/question.dart';
import 'package:akademikq/models/respondent.dart';
import 'package:akademikq/models/study_program.dart';
import 'package:akademikq/services/csv_export_builder.dart';
import 'package:akademikq/services/research_export_preparer.dart';
import 'package:akademikq/services/xlsx_export_builder.dart';
import 'package:excel_plus/excel_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 13, 10, 0);

  final prodi = StudyProgram(
    id: 'prodi-1',
    name: 'Teknik Informatika',
    isActive: true,
    createdAt: now,
  );
  final conc = Concentration(
    id: 'conc-1',
    studyProgramId: 'prodi-1',
    name: 'Software Engineer',
    isActive: true,
    createdAt: now,
  );
  final instrument = Instrument(
    id: 'inst-1',
    name: 'TIASS',
    version: '1.0',
    scaleType: 'Likert',
    scaleCount: 4,
    isActive: true,
    createdAt: now,
  );

  List<AnswerOption> makeOptions({bool decimal = false}) => [
        AnswerOption(
          id: 'opt-1',
          instrumentId: 'inst-1',
          optionLabel: 'STS',
          scoreValue: decimal ? 1.5 : 1.0,
          optionOrder: 1,
          createdAt: now,
        ),
        AnswerOption(
          id: 'opt-2',
          instrumentId: 'inst-1',
          optionLabel: 'TS',
          scoreValue: decimal ? 2.5 : 2.0,
          optionOrder: 2,
          createdAt: now,
        ),
        AnswerOption(
          id: 'opt-3',
          instrumentId: 'inst-1',
          optionLabel: 'S',
          scoreValue: decimal ? 3.5 : 3.0,
          optionOrder: 3,
          createdAt: now,
        ),
        AnswerOption(
          id: 'opt-4',
          instrumentId: 'inst-1',
          optionLabel: 'SS',
          scoreValue: decimal ? 4.5 : 4.0,
          optionOrder: 4,
          createdAt: now,
        ),
      ];

  Respondent makeResp(String id, String code, String nim, String name) =>
      Respondent(
        id: id,
        respondentCode: code,
        fullName: name,
        nim: nim,
        classType: ClassType.reguler,
        studyProgramId: 'prodi-1',
        concentrationId: 'conc-1',
        cohortYear: 2023,
        consentObtained: true,
        createdAt: now,
        updatedAt: now,
      );

  group('ResearchExportPreparer', () {
    test('1, 3, 8, 9, 10. Complete READY respondent with reverse & decimals',
        () {
      final options = makeOptions(decimal: true);
      final q1 = Question(
        id: 'q1',
        instrumentId: 'inst-1',
        questionCode: 'Q1',
        questionText: 'Normal question',
        dimension: 'Dim 1',
        questionOrder: 1,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );
      final q2 = Question(
        id: 'q2',
        instrumentId: 'inst-1',
        questionCode: 'Q2',
        questionText: 'Reverse question',
        dimension: 'Dim 1',
        questionOrder: 2,
        isReverseScored: true,
        isActive: true,
        createdAt: now,
      );

      final courses = {
        for (int s = 1; s <= 4; s++)
          'c$s': Course(
            id: 'c$s',
            studyProgramId: 'prodi-1',
            concentrationId: 'conc-1',
            cohortYear: 2023,
            semester: s,
            courseName: 'Matkul $s',
            normalizedName: 'matkul $s',
            isActive: true,
            createdAt: now,
            updatedAt: now,
          ),
      };

      final bundle = ResearchExportPreparer.prepare(
        RawExportInput(
          respondents: [makeResp('r1', 'RSP-01', '020231001', 'Andi')],
          studyProgramsById: {'prodi-1': prodi},
          concentrationsById: {'conc-1': conc},
          instrumentsById: {'inst-1': instrument},
          submissionsByRespondentId: {
            'r1': AssessmentSubmission(
              id: 'sub-1',
              respondentId: 'r1',
              instrumentId: 'inst-1',
              gpa: 3.75,
              status: AssessmentStatus.locked,
              lockedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          },
          questionsByInstrumentId: {
            'inst-1': [q1, q2],
          },
          optionsByInstrumentId: {'inst-1': options},
          answersBySubmissionId: {
            'sub-1': [
              AssessmentAnswer(
                id: 'a1',
                submissionId: 'sub-1',
                questionId: 'q1',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-2', // 2.5
                createdAt: now,
              ),
              AssessmentAnswer(
                id: 'a2',
                submissionId: 'sub-1',
                questionId: 'q2',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-1', // raw=1.5 -> rev=(4.5+1.5)-1.5=4.5
                createdAt: now,
              ),
            ],
          },
          semesterStatusesByRespondentId: {
            'r1': {
              1: AttendanceStatus.complete,
              2: AttendanceStatus.complete,
              3: AttendanceStatus.complete,
              4: AttendanceStatus.complete,
            },
          },
          attendanceRecordsByRespondentId: {
            'r1': [
              AttendanceRecord(
                id: 'ar1',
                respondentId: 'r1',
                courseId: 'c1',
                studyProgramId: 'prodi-1',
                concentrationId: 'conc-1',
                cohortYear: 2023,
                semester: 1,
                attendanceScore: 91.67,
                createdAt: now,
                updatedAt: now,
              ),
            ],
          },
          coursesById: courses,
          filterDescription: 'Semua responden',
          exportedAt: now,
        ),
      );

      final summary = bundle.summaryRows.single;
      // 2.5 + 4.5 = 7.0; minTotal=3.0, maxTotal=9.0 -> (7-3)/(9-3)*100 = 66.666...
      expect(summary.totalSkorSelfAssessment, 7.0);
      expect(summary.indeksSelfAssessment0To100, closeTo(66.67, 0.01));
      expect(summary.ipk, 3.75);
      expect(summary.rataRataAbsensiFinal, 91.67);

      final fuzzy = bundle.fuzzyRows.single;
      expect(fuzzy.statusKelayakanData, 'READY');
      expect(fuzzy.absensi, 91.67);
      expect(fuzzy.ipk, 3.75);
      expect(fuzzy.selfAssessment, closeTo(66.67, 0.01));
    });

    test('2, 6, 7. Partial SA, missing GPA, incomplete attendance -> INCOMPLETE',
        () {
      final options = makeOptions();
      final q1 = Question(
        id: 'q1',
        instrumentId: 'inst-1',
        questionCode: 'Q1',
        questionText: 'Q1',
        questionOrder: 1,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );
      final q2 = Question(
        id: 'q2',
        instrumentId: 'inst-1',
        questionCode: 'Q2',
        questionText: 'Q2',
        questionOrder: 2,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );

      final bundle = ResearchExportPreparer.prepare(
        RawExportInput(
          respondents: [makeResp('r1', 'RSP-01', '123', 'Budi')],
          studyProgramsById: {'prodi-1': prodi},
          concentrationsById: {'conc-1': conc},
          instrumentsById: {'inst-1': instrument},
          submissionsByRespondentId: {
            'r1': AssessmentSubmission(
              id: 'sub-1',
              respondentId: 'r1',
              instrumentId: 'inst-1',
              gpa: null,
              status: AssessmentStatus.draft,
              createdAt: now,
              updatedAt: now,
            ),
          },
          questionsByInstrumentId: {
            'inst-1': [q1, q2],
          },
          optionsByInstrumentId: {'inst-1': options},
          answersBySubmissionId: {
            'sub-1': [
              AssessmentAnswer(
                id: 'a1',
                submissionId: 'sub-1',
                questionId: 'q1',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-4',
                createdAt: now,
              ),
            ],
          },
          semesterStatusesByRespondentId: {
            'r1': {
              1: AttendanceStatus.complete,
              2: AttendanceStatus.inProgress,
            },
          },
          attendanceRecordsByRespondentId: {
            'r1': [
              AttendanceRecord(
                id: 'ar1',
                respondentId: 'r1',
                courseId: 'c1',
                studyProgramId: 'prodi-1',
                concentrationId: 'conc-1',
                cohortYear: 2023,
                semester: 1,
                attendanceScore: 80,
                createdAt: now,
                updatedAt: now,
              ),
            ],
          },
          coursesById: const {},
          filterDescription: 'Semua',
          exportedAt: now,
        ),
      );

      final summary = bundle.summaryRows.single;
      expect(summary.indeksSelfAssessment0To100, isNull);
      expect(summary.persentaseKelengkapanAssessment, 50.0);
      expect(summary.ipk, isNull);
      expect(summary.statusAbsensi, 'IN_PROGRESS');
      expect(summary.rataRataAbsensiSementara, 80.0);
      expect(summary.rataRataAbsensiFinal, isNull);

      final fuzzy = bundle.fuzzyRows.single;
      expect(fuzzy.statusKelayakanData, 'INCOMPLETE');
      expect(fuzzy.absensi, isNull);
      expect(fuzzy.ipk, isNull);
      expect(fuzzy.selfAssessment, isNull);
      expect(fuzzy.keteranganData, contains('Absensi'));
      expect(fuzzy.keteranganData, contains('IPK'));
      expect(fuzzy.keteranganData, contains('Self Assessment'));
    });

    test('4 & 5. Historical deactivated question preserved vs post-lock mismatch',
        () {
      final options = makeOptions();
      final q1 = Question(
        id: 'q1',
        instrumentId: 'inst-1',
        questionCode: 'Q1',
        questionText: 'Active Q1',
        questionOrder: 1,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );
      final q2Deactivated = Question(
        id: 'q2',
        instrumentId: 'inst-1',
        questionCode: 'Q2',
        questionText: 'Deactivated Q2',
        questionOrder: 2,
        isReverseScored: false,
        isActive: false,
        createdAt: now,
      );
      final q3NewActive = Question(
        id: 'q3',
        instrumentId: 'inst-1',
        questionCode: 'Q3',
        questionText: 'New Q3 added after lock',
        questionOrder: 3,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );

      // Case A: q2 was deactivated after lock, all active questions (q1) answered
      final bundleA = ResearchExportPreparer.prepare(
        RawExportInput(
          respondents: [makeResp('r1', 'RSP-01', '111', 'Cici')],
          studyProgramsById: {'prodi-1': prodi},
          concentrationsById: {'conc-1': conc},
          instrumentsById: {'inst-1': instrument},
          submissionsByRespondentId: {
            'r1': AssessmentSubmission(
              id: 'sub-1',
              respondentId: 'r1',
              instrumentId: 'inst-1',
              gpa: 3.5,
              status: AssessmentStatus.locked,
              lockedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          },
          questionsByInstrumentId: {
            'inst-1': [q1, q2Deactivated],
          },
          optionsByInstrumentId: {'inst-1': options},
          answersBySubmissionId: {
            'sub-1': [
              AssessmentAnswer(
                id: 'a1',
                submissionId: 'sub-1',
                questionId: 'q1',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-4',
                createdAt: now,
              ),
              AssessmentAnswer(
                id: 'a2',
                submissionId: 'sub-1',
                questionId: 'q2',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-4',
                createdAt: now,
              ),
            ],
          },
          semesterStatusesByRespondentId: const {},
          attendanceRecordsByRespondentId: const {},
          coursesById: const {},
          filterDescription: 'Test',
          exportedAt: now,
        ),
      );
      expect(bundleA.summaryRows.single.jumlahSoalDiharapkan, 2);
      expect(bundleA.summaryRows.single.indeksSelfAssessment0To100, 100.0);

      // Case B: q3NewActive added after lock -> mismatch -> normalizedIndex null
      final bundleB = ResearchExportPreparer.prepare(
        RawExportInput(
          respondents: [makeResp('r1', 'RSP-01', '111', 'Cici')],
          studyProgramsById: {'prodi-1': prodi},
          concentrationsById: {'conc-1': conc},
          instrumentsById: {'inst-1': instrument},
          submissionsByRespondentId: {
            'r1': AssessmentSubmission(
              id: 'sub-1',
              respondentId: 'r1',
              instrumentId: 'inst-1',
              gpa: 3.5,
              status: AssessmentStatus.locked,
              lockedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          },
          questionsByInstrumentId: {
            'inst-1': [q1, q2Deactivated, q3NewActive],
          },
          optionsByInstrumentId: {'inst-1': options},
          answersBySubmissionId: {
            'sub-1': [
              AssessmentAnswer(
                id: 'a1',
                submissionId: 'sub-1',
                questionId: 'q1',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-4',
                createdAt: now,
              ),
              AssessmentAnswer(
                id: 'a2',
                submissionId: 'sub-1',
                questionId: 'q2',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-4',
                createdAt: now,
              ),
            ],
          },
          semesterStatusesByRespondentId: const {},
          attendanceRecordsByRespondentId: const {},
          coursesById: const {},
          filterDescription: 'Test',
          exportedAt: now,
        ),
      );
      expect(bundleB.summaryRows.single.indeksSelfAssessment0To100, isNull);
      expect(bundleB.fuzzyRows.single.statusKelayakanData, 'INCOMPLETE');
    });
  });

  group('CsvExportBuilder & XlsxExportBuilder', () {
    test('11–15. CSV BOM/escaping & XLSX 5-sheet structure, text NIM, FreezePanes, AutoFilter',
        () async {
      final options = makeOptions();
      final q1 = Question(
        id: 'q1',
        instrumentId: 'inst-1',
        questionCode: 'Q1',
        questionText: 'Pertanyaan dengan "kutip", koma,\ndan baris baru',
        dimension: 'Dimensi 1',
        questionOrder: 1,
        isReverseScored: false,
        isActive: true,
        createdAt: now,
      );
      final course = Course(
        id: 'c1',
        studyProgramId: 'prodi-1',
        concentrationId: 'conc-1',
        cohortYear: 2023,
        semester: 1,
        courseName: 'Basis Data',
        normalizedName: 'basis data',
        isActive: true,
        createdAt: now,
        updatedAt: now,
      );

      final bundle = ResearchExportPreparer.prepare(
        RawExportInput(
          respondents: [
            makeResp('r1', 'RSP-2026-0001', '02023101001', 'Rinda, S.Kom'),
            makeResp('r2', 'RSP-2026-0002', '02023101002', 'Budi "Santoso"'),
          ],
          studyProgramsById: {'prodi-1': prodi},
          concentrationsById: {'conc-1': conc},
          instrumentsById: {'inst-1': instrument},
          submissionsByRespondentId: {
            'r1': AssessmentSubmission(
              id: 'sub-1',
              respondentId: 'r1',
              instrumentId: 'inst-1',
              gpa: 3.90,
              status: AssessmentStatus.locked,
              lockedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          },
          questionsByInstrumentId: {
            'inst-1': [q1],
          },
          optionsByInstrumentId: {'inst-1': options},
          answersBySubmissionId: {
            'sub-1': [
              AssessmentAnswer(
                id: 'a1',
                submissionId: 'sub-1',
                questionId: 'q1',
                instrumentId: 'inst-1',
                answerOptionId: 'opt-4',
                createdAt: now,
              ),
            ],
          },
          semesterStatusesByRespondentId: {
            'r1': {
              1: AttendanceStatus.complete,
              2: AttendanceStatus.complete,
              3: AttendanceStatus.complete,
              4: AttendanceStatus.complete,
            },
          },
          attendanceRecordsByRespondentId: {
            'r1': [
              AttendanceRecord(
                id: 'ar1',
                respondentId: 'r1',
                courseId: 'c1',
                studyProgramId: 'prodi-1',
                concentrationId: 'conc-1',
                cohortYear: 2023,
                semester: 1,
                attendanceScore: 95.5,
                createdAt: now,
                updatedAt: now,
              ),
            ],
          },
          coursesById: {'c1': course},
          filterDescription: 'Prodi: Teknik Informatika',
          exportedAt: now,
        ),
      );

      // Verify CSV BOM & escaping
      final rekapCsvBytes =
          CsvExportBuilder.buildBytes(bundle, CsvDatasetType.rekapResponden);
      expect(rekapCsvBytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final rekapCsvText = utf8.decode(rekapCsvBytes.sublist(3));
      expect(rekapCsvText, contains('"Rinda, S.Kom"'));
      expect(rekapCsvText, contains('"Budi ""Santoso"""'));

      final answerCsvText = utf8.decode(
        CsvExportBuilder.buildBytes(
          bundle,
          CsvDatasetType.detailSelfAssessment,
        ).sublist(3),
      );
      expect(
        answerCsvText,
        contains('"Pertanyaan dengan ""kutip"", koma,\ndan baris baru"'),
      );

      // Verify XLSX structure, cell types, freeze panes, and AutoFilter XML
      final xlsxBytes = XlsxExportBuilder.buildBytes(bundle);
      final decoded = Excel.decodeBytes(xlsxBytes);
      expect(
        decoded.tables.keys.toList(),
        [
          'Metadata',
          'Rekap Responden',
          'Dataset Fuzzy Tsukamoto',
          'Detail Self Assessment',
          'Detail Absensi',
        ],
      );

      final fuzzySheet = decoded.tables['Dataset Fuzzy Tsukamoto']!;
      expect(fuzzySheet.maxRows, 3); // header + 2 respondents
      // Leading zero preserved as TextCellValue
      final nimCell = fuzzySheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1))
          .value;
      expect(nimCell, isA<TextCellValue>());
      expect((nimCell as TextCellValue).value.text, '02023101001');

      // Missing values in row 2 (r2) remain null/blank
      final missingGpaCell = fuzzySheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 2))
          .value;
      expect(missingGpaCell, isNull);

      // Inspect frozen panes and autoFilter properties on decoded sheets
      expect(fuzzySheet.frozenRows, 1);
      expect(fuzzySheet.autoFilter, 'A1:H3');
      expect(decoded.tables['Rekap Responden']!.frozenRows, 1);
      expect(decoded.tables['Rekap Responden']!.autoFilter, isNotNull);
      expect(decoded.tables['Detail Self Assessment']!.frozenRows, 1);
      expect(decoded.tables['Detail Self Assessment']!.autoFilter, isNotNull);
      expect(decoded.tables['Detail Absensi']!.frozenRows, 1);
      expect(decoded.tables['Detail Absensi']!.autoFilter, isNotNull);

      // Also write representative sample files to scratch for inspection
      final scratchDir = Directory(
        'C:/Users/DD/.gemini/antigravity/brain/e23fc4a3-b61b-4e41-9eb8-4df989dcd1b3/scratch',
      );
      await scratchDir.create(recursive: true);
      await File('${scratchDir.path}/sample_rekap.csv')
          .writeAsBytes(rekapCsvBytes);
      await File('${scratchDir.path}/sample_fuzzy.csv').writeAsBytes(
        CsvExportBuilder.buildBytes(bundle, CsvDatasetType.datasetFuzzyTsukamoto),
      );
      await File('${scratchDir.path}/sample_research_workbook.xlsx')
          .writeAsBytes(xlsxBytes);
    });
  });
}
