import 'dart:typed_data';

import 'package:excel_plus/excel_plus.dart';
import 'package:intl/intl.dart';

import 'research_export_preparer.dart';

/// Pure XLSX workbook generator producing a 5-worksheet research workbook.
class XlsxExportBuilder {
  const XlsxExportBuilder._();

  static const _sheetMetadata = 'Metadata';
  static const _sheetRekap = 'Rekap Responden';
  static const _sheetFuzzy = 'Dataset Fuzzy Tsukamoto';
  static const _sheetAnswers = 'Detail Self Assessment';
  static const _sheetAttendance = 'Detail Absensi';

  static final _dateTimeFmt = DateFormat('yyyy-MM-dd HH:mm');

  static final _amberHeaderBg = ExcelColor.fromHexString('#B45309');
  static final _amberSubBg = ExcelColor.fromHexString('#FEF3C7');
  static final _amberTitleFg = ExcelColor.fromHexString('#B45309');
  static final _zebraBg = ExcelColor.fromHexString('#F9FAFB');
  static final _readyBg = ExcelColor.fromHexString('#DCFCE7');
  static final _readyFg = ExcelColor.fromHexString('#166534');
  static final _incompleteBg = ExcelColor.fromHexString('#FEF3C7');
  static final _incompleteFg = ExcelColor.fromHexString('#92400E');
  static final _thinBorder = Border(
    borderStyle: BorderStyle.Thin,
    borderColorHex: ExcelColor.fromHexString('#D1D5DB'),
  );

  static Uint8List buildBytes(PreparedExportBundle bundle) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();

    _buildMetadataSheet(excel[_sheetMetadata], bundle);
    _buildRekapSheet(excel[_sheetRekap], bundle);
    _buildFuzzySheet(excel[_sheetFuzzy], bundle);
    _buildAnswerDetailSheet(excel[_sheetAnswers], bundle);
    _buildAttendanceDetailSheet(excel[_sheetAttendance], bundle);

    if (defaultSheet != null &&
        defaultSheet != _sheetMetadata &&
        excel.tables.containsKey(defaultSheet)) {
      excel.delete(defaultSheet);
    }

    final saved = excel.save();
    if (saved == null) {
      throw StateError('Gagal menghasilkan file Excel (.xlsx).');
    }
    return Uint8List.fromList(saved);
  }

  // ===========================================================================
  // Worksheet 1: Metadata
  // ===========================================================================
  static void _buildMetadataSheet(Sheet sheet, PreparedExportBundle bundle) {
    final titleStyle = CellStyle(
      bold: true,
      fontSize: 13,
      fontColorHex: _amberTitleFg,
    );
    final sectionStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: _amberTitleFg,
      backgroundColorHex: _amberSubBg,
      leftBorder: _thinBorder,
      rightBorder: _thinBorder,
      topBorder: _thinBorder,
      bottomBorder: _thinBorder,
    );
    final keyStyle = CellStyle(
      bold: true,
      fontSize: 10,
      verticalAlign: VerticalAlign.Top,
      leftBorder: _thinBorder,
      rightBorder: _thinBorder,
      topBorder: _thinBorder,
      bottomBorder: _thinBorder,
    );
    final valStyle = CellStyle(
      fontSize: 10,
      textWrapping: TextWrapping.WrapText,
      verticalAlign: VerticalAlign.Top,
      leftBorder: _thinBorder,
      rightBorder: _thinBorder,
      topBorder: _thinBorder,
      bottomBorder: _thinBorder,
    );

    void writePair(int row, String key, String value) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        TextCellValue(key),
        cellStyle: keyStyle,
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row),
        TextCellValue(value),
        cellStyle: valStyle,
      );
    }

    void writeSection(int row, String title) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        TextCellValue(title),
        cellStyle: sectionStyle,
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row),
        TextCellValue(''),
        cellStyle: sectionStyle,
      );
    }

    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      TextCellValue('AkademikQ — Metadata Dataset Penelitian'),
      cellStyle: titleStyle,
    );

    int row = 2;
    writeSection(row++, 'Informasi Export');
    writePair(row++, 'Aplikasi Sumber', 'AkademikQ (Pengumpulan Data Wawancara)');
    writePair(
      row++,
      'Waktu Export',
      _dateTimeFmt.format(bundle.exportedAt.toLocal()),
    );
    writePair(row++, 'Cakupan Filter Aktif', bundle.filterDescription);
    writePair(row++, 'Total Responden', '${bundle.respondentCount}');
    writePair(
      row++,
      'Status Kesiapan Fuzzy',
      'READY: ${bundle.readyCount} | INCOMPLETE: ${bundle.incompleteCount}',
    );

    row++;
    writeSection(row++, 'Deskripsi Worksheet');
    writePair(row++, _sheetRekap, 'Ringkasan 1 baris per responden (identitas, Self Assessment, IPK, absensi).');
    writePair(row++, _sheetFuzzy, 'Dataset sumber input untuk aplikasi terpisah AkademikFT (Fuzzy Tsukamoto).');
    writePair(row++, _sheetAnswers, 'Rincian jawaban per butir pertanyaan Self Assessment (termasuk skor efektif).');
    writePair(row++, _sheetAttendance, 'Rincian skor absensi per mata kuliah pada Semester 1–4.');

    row++;
    writeSection(row++, 'Definisi Variabel Input Fuzzy Tsukamoto (AkademikFT)');
    writePair(
      row++,
      'absensi',
      'Rata-rata aritmetika skor absensi mata kuliah (0–100) dari attendance_records. '
          'HANYA diisi jika seluruh Semester 1–4 berstatus COMPLETE dan minimal 1 MK tercatat. '
          'Nilai sementara tidak digunakan sebagai input final.',
    );
    writePair(
      row++,
      'ipk',
      'Nilai IPK tersimpan pada assessment_submissions.gpa (rentang 0.00–4.00). '
          'Dibiarkan kosong bila belum diisi; tidak pernah diganti 0.',
    );
    writePair(
      row++,
      'self_assessment',
      'Indeks skala 0–100: ((Total Skor Efektif - Skor Min) / (Skor Maks - Skor Min)) x 100, '
          'memperhitungkan butir reverse-scored. Hanya diisi jika seluruh butir yang berlaku terjawab lengkap.',
    );

    row++;
    writeSection(row++, 'Aturan Status READY / INCOMPLETE & Catatan Penting');
    writePair(
      row++,
      'READY',
      'Ketiga variabel input (absensi final, ipk, self_assessment) tersedia dan valid. '
          'READY hanya menyatakan kelayakan data input, bukan hasil/kategori prioritas Fuzzy.',
    );
    writePair(
      row++,
      'INCOMPLETE',
      'Satu atau lebih variabel input belum lengkap/kosong. Responden tetap disertakan agar dapat ditelusuri.',
    );
    writePair(
      row++,
      'Catatan Data Kosong',
      'Sel kosong pada dataset menandakan data belum tersedia/belum lengkap dan tidak pernah dianggap nol (0).',
    );

    sheet.setColumnWidth(0, 28);
    sheet.setColumnWidth(1, 88);
  }

  // ===========================================================================
  // Worksheet 2: Rekap Responden
  // ===========================================================================
  static void _buildRekapSheet(Sheet sheet, PreparedExportBundle bundle) {
    const headers = [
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
    ];

    final rows = bundle.summaryRows.map((r) {
      return <CellValue?>[
        TextCellValue(r.kodeResponden),
        TextCellValue(r.namaLengkap),
        TextCellValue(r.nim),
        TextCellValue(r.kelas),
        TextCellValue(r.programStudi),
        TextCellValue(r.konsentrasi),
        IntCellValue(r.angkatan),
        TextCellValue(r.statusSelfAssessment),
        IntCellValue(r.jumlahSoalTerjawab),
        r.jumlahSoalDiharapkan != null
            ? IntCellValue(r.jumlahSoalDiharapkan!)
            : null,
        r.persentaseKelengkapanAssessment != null
            ? DoubleCellValue(
                _round2(r.persentaseKelengkapanAssessment!),
              )
            : null,
        r.totalSkorSelfAssessment != null
            ? DoubleCellValue(_round2(r.totalSkorSelfAssessment!))
            : null,
        r.indeksSelfAssessment0To100 != null
            ? DoubleCellValue(_round2(r.indeksSelfAssessment0To100!))
            : null,
        r.ipk != null ? DoubleCellValue(_round2(r.ipk!)) : null,
        TextCellValue(r.statusAbsensi),
        IntCellValue(r.semesterLengkap),
        IntCellValue(r.jumlahMkTercatat),
        r.rataRataAbsensiSementara != null
            ? DoubleCellValue(_round2(r.rataRataAbsensiSementara!))
            : null,
        r.rataRataAbsensiFinal != null
            ? DoubleCellValue(_round2(r.rataRataAbsensiFinal!))
            : null,
        TextCellValue(_dateTimeFmt.format(r.tanggalPengumpulan.toLocal())),
        r.tanggalPenguncianAssessment != null
            ? TextCellValue(
                _dateTimeFmt.format(r.tanggalPenguncianAssessment!.toLocal()),
              )
            : null,
      ];
    }).toList();

    _writeTableSheet(
      sheet: sheet,
      headers: headers,
      rows: rows,
      decimalColumnIndices: const {10, 11, 12, 13, 17, 18},
    );
  }

  // ===========================================================================
  // Worksheet 3: Dataset Fuzzy Tsukamoto
  // ===========================================================================
  static void _buildFuzzySheet(Sheet sheet, PreparedExportBundle bundle) {
    const headers = [
      'kode_responden',
      'nim',
      'nama_lengkap',
      'absensi',
      'ipk',
      'self_assessment',
      'status_kelayakan_data',
      'keterangan_data',
    ];

    final rows = bundle.fuzzyRows.map((f) {
      return <CellValue?>[
        TextCellValue(f.kodeResponden),
        TextCellValue(f.nim),
        TextCellValue(f.namaLengkap),
        f.absensi != null ? DoubleCellValue(_round2(f.absensi!)) : null,
        f.ipk != null ? DoubleCellValue(_round2(f.ipk!)) : null,
        f.selfAssessment != null
            ? DoubleCellValue(_round2(f.selfAssessment!))
            : null,
        TextCellValue(f.statusKelayakanData),
        TextCellValue(f.keteranganData),
      ];
    }).toList();

    _writeTableSheet(
      sheet: sheet,
      headers: headers,
      rows: rows,
      decimalColumnIndices: const {3, 4, 5},
      customCellStyleForCell: (rowIdx, colIdx, val) {
        if (colIdx == 6 && val is TextCellValue) {
          final isReady = val.value.text == 'READY';
          return CellStyle(
            bold: true,
            horizontalAlign: HorizontalAlign.Center,
            backgroundColorHex: isReady ? _readyBg : _incompleteBg,
            fontColorHex: isReady ? _readyFg : _incompleteFg,
            leftBorder: _thinBorder,
            rightBorder: _thinBorder,
            topBorder: _thinBorder,
            bottomBorder: _thinBorder,
          );
        }
        return null;
      },
    );
  }

  // ===========================================================================
  // Worksheet 4: Detail Self Assessment
  // ===========================================================================
  static void _buildAnswerDetailSheet(
    Sheet sheet,
    PreparedExportBundle bundle,
  ) {
    const headers = [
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
    ];

    final rows = bundle.answerDetailRows.map((a) {
      return <CellValue?>[
        TextCellValue(a.kodeResponden),
        TextCellValue(a.nim),
        TextCellValue(a.namaLengkap),
        TextCellValue(a.instrumentName),
        TextCellValue(a.instrumentVersion),
        TextCellValue(a.questionCode),
        TextCellValue(a.dimensionName),
        TextCellValue(a.questionText),
        TextCellValue(a.originalAnswer),
        DoubleCellValue(_round2(a.effectiveScore)),
        BoolCellValue(a.isReverseScored),
      ];
    }).toList();

    _writeTableSheet(
      sheet: sheet,
      headers: headers,
      rows: rows,
      decimalColumnIndices: const {9},
    );
  }

  // ===========================================================================
  // Worksheet 5: Detail Absensi
  // ===========================================================================
  static void _buildAttendanceDetailSheet(
    Sheet sheet,
    PreparedExportBundle bundle,
  ) {
    const headers = [
      'kode_responden',
      'nim',
      'nama_lengkap',
      'semester',
      'course_id',
      'course_name',
      'attendance_score',
    ];

    final rows = bundle.attendanceDetailRows.map((d) {
      return <CellValue?>[
        TextCellValue(d.kodeResponden),
        TextCellValue(d.nim),
        TextCellValue(d.namaLengkap),
        IntCellValue(d.semester),
        TextCellValue(d.courseId),
        TextCellValue(d.courseName),
        DoubleCellValue(_round2(d.attendanceScore)),
      ];
    }).toList();

    _writeTableSheet(
      sheet: sheet,
      headers: headers,
      rows: rows,
      decimalColumnIndices: const {6},
    );
  }

  // ===========================================================================
  // Shared Table Writer (Headers, Freeze Panes, AutoFilter, Zebra, Widths)
  // ===========================================================================
  static void _writeTableSheet({
    required Sheet sheet,
    required List<String> headers,
    required List<List<CellValue?>> rows,
    Set<int> decimalColumnIndices = const {},
    CellStyle? Function(int rowIdx, int colIdx, CellValue? val)?
        customCellStyleForCell,
  }) {
    final headerStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: _amberHeaderBg,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      leftBorder: _thinBorder,
      rightBorder: _thinBorder,
      topBorder: _thinBorder,
      bottomBorder: _thinBorder,
    );

    final maxLengths = List<int>.generate(headers.length, (i) => headers[i].length);

    // Header row (index 0)
    for (int col = 0; col < headers.length; col++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0),
        TextCellValue(headers[col]),
        cellStyle: headerStyle,
      );
    }

    // Data rows (starting index 1)
    for (int r = 0; r < rows.length; r++) {
      final rowValues = rows[r];
      final isZebra = r.isOdd;
      final rowBg = isZebra ? _zebraBg : ExcelColor.none;

      for (int col = 0; col < headers.length; col++) {
        final val = col < rowValues.length ? rowValues[col] : null;
        final custom = customCellStyleForCell?.call(r, col, val);
        final isNumeric = val is IntCellValue || val is DoubleCellValue;
        final numFmt = decimalColumnIndices.contains(col)
            ? NumFormat.standard_2
            : NumFormat.standard_0;

        final style = custom ??
            CellStyle(
              fontSize: 10,
              backgroundColorHex: rowBg,
              horizontalAlign:
                  isNumeric ? HorizontalAlign.Right : HorizontalAlign.Left,
              verticalAlign: VerticalAlign.Center,
              leftBorder: _thinBorder,
              rightBorder: _thinBorder,
              topBorder: _thinBorder,
              bottomBorder: _thinBorder,
              numberFormat: numFmt,
            );

        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: col, rowIndex: r + 1),
          val,
          cellStyle: style,
        );

        final textLen = _displayLength(val);
        if (textLen > maxLengths[col]) {
          maxLengths[col] = textLen;
        }
      }
    }

    for (int col = 0; col < headers.length; col++) {
      final width = (maxLengths[col] + 4).clamp(12, 48).toDouble();
      sheet.setColumnWidth(col, width);
    }

    sheet.freezePanes(rows: 1);
    final lastRow = rows.isEmpty ? 0 : rows.length;
    sheet.setAutoFilter(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      CellIndex.indexByColumnRow(
        columnIndex: headers.length - 1,
        rowIndex: lastRow,
      ),
    );
  }

  static int _displayLength(CellValue? val) {
    if (val == null) return 0;
    return switch (val) {
      TextCellValue v => v.value.text?.length ?? 0,
      IntCellValue v => v.value.toString().length,
      DoubleCellValue v => v.value.toStringAsFixed(2).length,
      BoolCellValue v => v.value.toString().length,
      _ => 8,
    };
  }

  static double _round2(double value) =>
      double.parse(value.toStringAsFixed(2));
}
