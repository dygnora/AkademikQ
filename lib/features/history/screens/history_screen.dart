import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/concentration.dart';
import '../../../models/respondent_research_summary.dart';
import '../../../models/study_program.dart';
import '../../../repositories/master_repository.dart';
import '../../../services/csv_export_builder.dart';
import '../../../services/export_service.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../master_management/controllers/master_providers.dart';
import '../../respondents/screens/respondent_detail_screen.dart';

final allConcentrationsProvider =
    FutureProvider<List<Concentration>>((ref) async {
  return ref.watch(masterRepositoryProvider).fetchConcentrations();
});

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _searchQuery = '';
  String? _programFilter;
  String? _concentrationFilter;
  int? _cohortFilter;
  AttendanceStatus? _attendanceFilter;
  bool _isExporting = false;

  List<RespondentResearchSummary> _applyFilters(
    List<RespondentResearchSummary> items,
  ) {
    return items.where((r) {
      if (_searchQuery.isNotEmpty) {
        final matchesName = r.fullName.toLowerCase().contains(_searchQuery);
        final matchesNim = r.nim.toLowerCase().contains(_searchQuery);
        if (!matchesName && !matchesNim) return false;
      }
      if (_programFilter != null && r.studyProgramId != _programFilter) {
        return false;
      }
      if (_concentrationFilter != null &&
          r.concentrationId != _concentrationFilter) {
        return false;
      }
      if (_cohortFilter != null && r.cohortYear != _cohortFilter) {
        return false;
      }
      if (_attendanceFilter != null &&
          r.attendanceCompletionStatus != _attendanceFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  String _buildFilterDescription(
    Map<String, String> programMap,
    Map<String, String> concMap,
  ) {
    final parts = <String>[];
    if (_searchQuery.isNotEmpty) parts.add('Cari: "$_searchQuery"');
    if (_programFilter != null) {
      parts.add('Prodi: ${programMap[_programFilter] ?? _programFilter}');
    }
    if (_concentrationFilter != null) {
      parts.add('Konsentrasi: ${concMap[_concentrationFilter] ?? _concentrationFilter}');
    }
    if (_attendanceFilter != null) {
      parts.add('Absensi: ${_attendanceFilter!.label}');
    }
    if (_cohortFilter != null) {
      parts.add('Angkatan: $_cohortFilter');
    }
    return parts.isEmpty ? 'Semua responden (tanpa filter)' : parts.join(' • ');
  }

  Future<void> _showExportSheet(
    List<RespondentResearchSummary> items,
    String filterDescription,
  ) async {
    if (_isExporting) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data responden untuk diexport.'),
        ),
      );
      return;
    }

    final selection = await showModalBottomSheet<({bool isExcel, CsvDatasetType csvType})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ExportOptionsSheet(
        respondentCount: items.length,
        filterDescription: filterDescription,
      ),
    );

    if (selection == null || !mounted) return;

    setState(() => _isExporting = true);
    try {
      final service = ref.read(exportServiceProvider);
      if (selection.isExcel) {
        await service.exportExcelWorkbook(
          items,
          filterDescription: filterDescription,
        );
      } else {
        await service.exportCsvDataset(
          items,
          dataset: selection.csvType,
          filterDescription: filterDescription,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              selection.isExcel
                  ? 'Workbook Excel (.xlsx) siap dibagikan (${items.length} responden).'
                  : 'File CSV ${selection.csvType.title} siap dibagikan (${items.length} responden).',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal export data: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _refreshHistory() async {
    ref.invalidate(dashboardSummariesProvider);
    ref.invalidate(allStudyProgramsProvider);
    ref.invalidate(allConcentrationsProvider);
    try {
      await ref.read(dashboardSummariesProvider.future);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Riwayat responden diperbarui.'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat ulang: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final summariesAsync = ref.watch(dashboardSummariesProvider);
    final programsAsync = ref.watch(allStudyProgramsProvider);
    final concentrationsAsync = ref.watch(allConcentrationsProvider);

    final programs = programsAsync.value ?? <StudyProgram>[];
    final concentrations = concentrationsAsync.value ?? <Concentration>[];
    final programMap = {for (final p in programs) p.id: p.name};
    final concMap = {for (final c in concentrations) c.id: c.name};

    final currentFiltered = summariesAsync.value != null
        ? _applyFilters(summariesAsync.value!)
        : <RespondentResearchSummary>[];
    final filterDescription = _buildFilterDescription(programMap, concMap);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Responden'),
        actions: [
          IconButton(
            tooltip: 'Export Data (Excel / CSV)',
            onPressed: _isExporting
                ? null
                : () => _showExportSheet(currentFiltered, filterDescription),
            icon: _isExporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _refreshHistory,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari nama atau NIM responden...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChipDropdown<String>(
                        label: _programFilter != null
                            ? (programMap[_programFilter] ?? 'Prodi')
                            : 'Semua Prodi',
                        items: {
                          null: 'Semua Prodi',
                          for (final p in programs) p.id: p.name,
                        },
                        onSelected: (val) => setState(() {
                          _programFilter = val;
                          _concentrationFilter = null;
                        }),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipDropdown<String>(
                        label: _concentrationFilter != null
                            ? (concMap[_concentrationFilter] ?? 'Konsentrasi')
                            : 'Semua Konsentrasi',
                        items: {
                          null: 'Semua Konsentrasi',
                          for (final c in concentrations.where(
                            (c) =>
                                _programFilter == null ||
                                c.studyProgramId == _programFilter,
                          ))
                            c.id: c.name,
                        },
                        onSelected: (val) =>
                            setState(() => _concentrationFilter = val),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipDropdown<AttendanceStatus>(
                        label: _attendanceFilter?.label ?? 'Status Absensi',
                        items: {
                          null: 'Semua Status Absensi',
                          for (final s in AttendanceStatus.values) s: s.label,
                        },
                        onSelected: (val) =>
                            setState(() => _attendanceFilter = val),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipDropdown<int>(
                        label: _cohortFilter != null
                            ? 'Angkatan $_cohortFilter'
                            : 'Semua Angkatan',
                        items: {
                          null: 'Semua Angkatan',
                          for (final y in List.generate(
                            8,
                            (i) => DateTime.now().year - 5 + i,
                          ))
                            y: '$y',
                        },
                        onSelected: (val) =>
                            setState(() => _cohortFilter = val),
                      ),
                      if (_programFilter != null ||
                          _concentrationFilter != null ||
                          _attendanceFilter != null ||
                          _cohortFilter != null) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.clear, size: 16),
                          label: const Text('Reset'),
                          onPressed: () => setState(() {
                            _programFilter = null;
                            _concentrationFilter = null;
                            _attendanceFilter = null;
                            _cohortFilter = null;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: summariesAsync.when(
              skipLoadingOnRefresh: false,
              data: (items) {
                final filtered = _applyFilters(items);

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text('Tidak ada responden yang sesuai filter.'),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final prodi = programMap[item.studyProgramId] ?? '-';
                    final conc = concMap[item.concentrationId] ?? '-';
                    final saDone = item.assessmentStatus?.isLocked == true;

                    return Card(
                      child: ListTile(
                        title: Text(
                          item.fullName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('NIM: ${item.nim} • Angkatan ${item.cohortYear}'),
                              Text('$prodi — $conc'),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _MiniBadge(
                                    text: saDone
                                        ? 'SA: Terkunci'
                                        : 'SA: Belum Selesai',
                                    color: saDone ? Colors.teal : Colors.grey,
                                  ),
                                  _MiniBadge(
                                    text: item.gpa != null
                                        ? 'IPK: ${item.gpa!.toStringAsFixed(2)}'
                                        : 'IPK: -',
                                    color: item.gpa != null
                                        ? Colors.blue
                                        : Colors.grey,
                                  ),
                                  _MiniBadge(
                                    text:
                                        'Absensi: ${item.attendanceCompletionStatus.label}',
                                    color: switch (
                                        item.attendanceCompletionStatus) {
                                      AttendanceStatus.complete => Colors.green,
                                      AttendanceStatus.inProgress =>
                                        Colors.orange,
                                      AttendanceStatus.notStarted =>
                                        Colors.grey,
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => RespondentDetailScreen(
                                respondentId: item.respondentId,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text('Gagal memuat riwayat: $err')),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuSelection<T> {
  const _MenuSelection(this.value);
  final T? value;
}

class _FilterChipDropdown<T> extends StatelessWidget {
  const _FilterChipDropdown({
    required this.label,
    required this.items,
    required this.onSelected,
  });

  final String label;
  final Map<T?, String> items;
  final void Function(T? value) onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_MenuSelection<T>>(
      onSelected: (selection) => onSelected(selection.value),
      itemBuilder: (_) => items.entries
          .map(
            (e) => PopupMenuItem<_MenuSelection<T>>(
              value: _MenuSelection<T>(e.key),
              child: Text(e.value),
            ),
          )
          .toList(),
      child: Chip(
        label: Text(label),
        deleteIcon: const Icon(Icons.arrow_drop_down, size: 18),
        onDeleted: null,
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _ExportOptionsSheet extends StatefulWidget {
  const _ExportOptionsSheet({
    required this.respondentCount,
    required this.filterDescription,
  });

  final int respondentCount;
  final String filterDescription;

  @override
  State<_ExportOptionsSheet> createState() => _ExportOptionsSheetState();
}

class _ExportOptionsSheetState extends State<_ExportOptionsSheet> {
  bool _isExcel = true;
  CsvDatasetType _csvType = CsvDatasetType.rekapResponden;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Export Dataset Penelitian',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${widget.respondentCount} responden • ${widget.filterDescription}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.table_chart_outlined),
                    label: Text('Excel (.xlsx)'),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.description_outlined),
                    label: Text('CSV (.csv)'),
                  ),
                ],
                selected: {_isExcel},
                onSelectionChanged: (val) =>
                    setState(() => _isExcel = val.first),
              ),
              const SizedBox(height: 14),
              if (_isExcel)
                Card(
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Workbook Lengkap (5 Worksheet)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 6),
                        Text(
                          '• Metadata (definisi variabel & catatan dataset)\n'
                          '• Rekap Responden (identitas, SA, IPK, absensi)\n'
                          '• Dataset Fuzzy Tsukamoto (READY / INCOMPLETE)\n'
                          '• Detail Self Assessment (per pertanyaan)\n'
                          '• Detail Absensi (per mata kuliah Sem 1–4)',
                          style: TextStyle(fontSize: 13, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                )
              else
                RadioGroup<CsvDatasetType>(
                  groupValue: _csvType,
                  onChanged: (val) {
                    if (val != null) setState(() => _csvType = val);
                  },
                  child: Column(
                    children: CsvDatasetType.values.map((type) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: RadioListTile<CsvDatasetType>(
                          value: type,
                          title: Text(
                            type.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            type.subtitle,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(
                    context,
                    (isExcel: _isExcel, csvType: _csvType),
                  );
                },
                icon: const Icon(Icons.share_outlined),
                label: Text(
                  _isExcel
                      ? 'Export Excel (.xlsx)'
                      : 'Export CSV (${_csvType.title})',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
