import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/concentration.dart';
import '../../../models/respondent_research_summary.dart';
import '../../../models/study_program.dart';
import '../../../repositories/master_repository.dart';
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

  Future<void> _exportCsv(List<RespondentResearchSummary> items) async {
    if (_isExporting) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data responden untuk diexport.')),
      );
      return;
    }
    setState(() => _isExporting = true);
    try {
      await ref.read(exportServiceProvider).exportAllRespondentsCsv(items);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal export CSV: $e')),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Responden'),
        actions: [
          IconButton(
            tooltip: 'Export Rekap CSV',
            onPressed:
                _isExporting ? null : () => _exportCsv(currentFiltered),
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
