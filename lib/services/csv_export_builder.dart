import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import 'research_export_preparer.dart';

enum CsvDatasetType {
  rekapResponden(
    title: 'Rekap Responden',
    subtitle: '1 baris per responden: identitas, Self Assessment, IPK, absensi',
    filePrefix: 'AkademikQ_Rekap_Responden',
  ),
  datasetFuzzyTsukamoto(
    title: 'Dataset Fuzzy Tsukamoto',
    subtitle: 'Input siap AkademikFT (absensi, ipk, self_assessment, READY/INCOMPLETE)',
    filePrefix: 'AkademikQ_Dataset_Fuzzy',
  ),
  detailSelfAssessment(
    title: 'Detail Self Assessment',
    subtitle: '1 baris per jawaban pertanyaan (butir, dimensi, skor efektif)',
    filePrefix: 'AkademikQ_Detail_SelfAssessment',
  ),
  detailAbsensi(
    title: 'Detail Absensi',
    subtitle: '1 baris per skor mata kuliah tercatat (Semester 1–4)',
    filePrefix: 'AkademikQ_Detail_Absensi',
  );

  const CsvDatasetType({
    required this.title,
    required this.subtitle,
    required this.filePrefix,
  });

  final String title;
  final String subtitle;
  final String filePrefix;
}

/// Pure CSV generator producing UTF-8 BOM encoded bytes for 4 research datasets.
class CsvExportBuilder {
  const CsvExportBuilder._();

  static final _dateTimeFmt = DateFormat('yyyy-MM-dd HH:mm');

  static Uint8List buildBytes(
    PreparedExportBundle bundle,
    CsvDatasetType dataset,
  ) {
    final buffer = StringBuffer()..write('\uFEFF');

    switch (dataset) {
      case CsvDatasetType.rekapResponden:
        _writeRow(buffer, const [
          'kode_responden',
          'nama_lengkap',
          'nim',
          'kelas',
          'program_studi',
          'konsentrasi',
          'angkatan',
          'status_self_assessment',
          'jumlah_soal_terjawab',
          'jumlah_soal_diharapkan',
          'persentase_kelengkapan_assessment',
          'total_skor_self_assessment',
          'indeks_self_assessment_0_100',
          'ipk',
          'status_absensi',
          'semester_lengkap',
          'jumlah_mk_tercatat',
          'rata_rata_absensi_sementara',
          'rata_rata_absensi_final',
          'tanggal_pengumpulan',
          'tanggal_penguncian_assessment',
        ]);
        for (final r in bundle.summaryRows) {
          _writeRow(buffer, [
            r.kodeResponden,
            r.namaLengkap,
            r.nim,
            r.kelas,
            r.programStudi,
            r.konsentrasi,
            '${r.angkatan}',
            r.statusSelfAssessment,
            '${r.jumlahSoalTerjawab}',
            r.jumlahSoalDiharapkan != null ? '${r.jumlahSoalDiharapkan}' : '',
            _fmtDecimal(r.persentaseKelengkapanAssessment),
            _fmtFlexibleScore(r.totalSkorSelfAssessment),
            _fmtDecimal(r.indeksSelfAssessment0To100),
            _fmtDecimal(r.ipk),
            r.statusAbsensi,
            '${r.semesterLengkap}',
            '${r.jumlahMkTercatat}',
            _fmtDecimal(r.rataRataAbsensiSementara),
            _fmtDecimal(r.rataRataAbsensiFinal),
            _dateTimeFmt.format(r.tanggalPengumpulan.toLocal()),
            r.tanggalPenguncianAssessment != null
                ? _dateTimeFmt.format(r.tanggalPenguncianAssessment!.toLocal())
                : '',
          ]);
        }

      case CsvDatasetType.datasetFuzzyTsukamoto:
        _writeRow(buffer, const [
          'kode_responden',
          'nim',
          'nama_lengkap',
          'absensi',
          'ipk',
          'self_assessment',
          'status_kelayakan_data',
          'keterangan_data',
        ]);
        for (final f in bundle.fuzzyRows) {
          _writeRow(buffer, [
            f.kodeResponden,
            f.nim,
            f.namaLengkap,
            _fmtDecimal(f.absensi),
            _fmtDecimal(f.ipk),
            _fmtDecimal(f.selfAssessment),
            f.statusKelayakanData,
            f.keteranganData,
          ]);
        }

      case CsvDatasetType.detailSelfAssessment:
        _writeRow(buffer, const [
          'kode_responden',
          'nim',
          'nama_lengkap',
          'instrument_name',
          'instrument_version',
          'question_code',
          'dimension_name',
          'question_text',
          'original_answer',
          'effective_score',
          'is_reverse_scored',
        ]);
        for (final a in bundle.answerDetailRows) {
          _writeRow(buffer, [
            a.kodeResponden,
            a.nim,
            a.namaLengkap,
            a.instrumentName,
            a.instrumentVersion,
            a.questionCode,
            a.dimensionName,
            a.questionText,
            a.originalAnswer,
            _fmtFlexibleScore(a.effectiveScore),
            a.isReverseScored ? 'true' : 'false',
          ]);
        }

      case CsvDatasetType.detailAbsensi:
        _writeRow(buffer, const [
          'kode_responden',
          'nim',
          'nama_lengkap',
          'semester',
          'course_id',
          'course_name',
          'attendance_score',
        ]);
        for (final d in bundle.attendanceDetailRows) {
          _writeRow(buffer, [
            d.kodeResponden,
            d.nim,
            d.namaLengkap,
            '${d.semester}',
            d.courseId,
            d.courseName,
            _fmtDecimal(d.attendanceScore),
          ]);
        }
    }

    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  static void _writeRow(StringBuffer buffer, List<String> fields) {
    buffer.writeln(fields.map(_escape).join(','));
  }

  static String _escape(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  static String _fmtDecimal(double? value) {
    if (value == null) return '';
    return value.toStringAsFixed(2);
  }

  static String _fmtFlexibleScore(double? value) {
    if (value == null) return '';
    return value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }
}
