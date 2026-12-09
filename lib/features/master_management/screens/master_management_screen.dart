import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/validators/app_validators.dart';
import '../../../models/concentration.dart';
import '../../../models/course.dart';
import '../../../models/study_program.dart';
import '../../../repositories/master_repository.dart';
import '../controllers/master_providers.dart';
import 'instruments_tab.dart';

class MasterManagementScreen extends ConsumerWidget {
  const MasterManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pengelolaan Master Data'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang master data',
              onPressed: () {
                ref.invalidate(allStudyProgramsProvider);
                ref.invalidate(activeStudyProgramsProvider);
                ref.invalidate(concentrationsByProgramProvider);
                ref.invalidate(activeConcentrationsByProgramProvider);
                ref.invalidate(coursesByFilterProvider);
                ref.invalidate(allInstrumentsProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Master data dimuat ulang.'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Program Studi'),
              Tab(text: 'Konsentrasi'),
              Tab(text: 'Mata Kuliah'),
              Tab(text: 'Instrumen'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _StudyProgramsTab(),
            _ConcentrationsTab(),
            _CoursesTab(),
            InstrumentsTab(),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Tab 1: Program Studi
// =============================================================================
class _StudyProgramsTab extends ConsumerWidget {
  const _StudyProgramsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final programsAsync = ref.watch(allStudyProgramsProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStudyProgramDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Prodi'),
      ),
      body: programsAsync.when(
        data: (programs) {
          if (programs.isEmpty) {
            return const Center(
              child: Text('Belum ada data Program Studi.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: programs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = programs[index];
              return Card(
                child: ListTile(
                  title: Text(item.name),
                  subtitle: Text(item.isActive ? 'Aktif' : 'Nonaktif'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: item.isActive,
                        onChanged: (val) async {
                          await _runAction(context, () async {
                            await ref
                                .read(masterRepositoryProvider)
                                .updateStudyProgram(
                                  id: item.id,
                                  name: item.name,
                                  isActive: val,
                                );
                            ref.invalidate(allStudyProgramsProvider);
                            ref.invalidate(activeStudyProgramsProvider);
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            _showStudyProgramDialog(context, ref, existing: item),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Gagal memuat: $err')),
      ),
    );
  }

  Future<void> _showStudyProgramDialog(
    BuildContext context,
    WidgetRef ref, {
    StudyProgram? existing,
  }) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Program Studi' : 'Edit Program Studi'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Nama program studi'),
            decoration: const InputDecoration(
              labelText: 'Nama Program Studi',
              hintText: 'Contoh: Teknik Informatika',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      await _runAction(context, () async {
        final repo = ref.read(masterRepositoryProvider);
        if (existing == null) {
          await repo.createStudyProgram(controller.text);
        } else {
          await repo.updateStudyProgram(
            id: existing.id,
            name: controller.text,
            isActive: existing.isActive,
          );
        }
        ref.invalidate(allStudyProgramsProvider);
        ref.invalidate(activeStudyProgramsProvider);
      });
    }
    controller.dispose();
  }
}

// =============================================================================
// Tab 2: Konsentrasi
// =============================================================================
class _ConcentrationsTab extends ConsumerStatefulWidget {
  const _ConcentrationsTab();

  @override
  ConsumerState<_ConcentrationsTab> createState() => _ConcentrationsTabState();
}

class _ConcentrationsTabState extends ConsumerState<_ConcentrationsTab> {
  String? _selectedProgramId;

  @override
  Widget build(BuildContext context) {
    final programsAsync = ref.watch(allStudyProgramsProvider);

    return Scaffold(
      floatingActionButton: _selectedProgramId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showConcentrationDialog(
                context,
                programId: _selectedProgramId!,
              ),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Konsentrasi'),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: programsAsync.when(
              data: (programs) {
                if (programs.isEmpty) {
                  return const Text('Tambahkan Program Studi terlebih dahulu.');
                }
                if (_selectedProgramId == null ||
                    !programs.any((p) => p.id == _selectedProgramId)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() => _selectedProgramId = programs.first.id);
                    }
                  });
                }
                return DropdownButtonFormField<String>(
                  initialValue: programs.any((p) => p.id == _selectedProgramId)
                      ? _selectedProgramId
                      : programs.first.id,
                  decoration: const InputDecoration(labelText: 'Program Studi'),
                  items: programs
                      .map((p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(p.name),
                          ))
                      .toList(),
                  onChanged: (val) => setState(() => _selectedProgramId = val),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Gagal memuat prodi: $err'),
            ),
          ),
          Expanded(
            child: _selectedProgramId == null
                ? const Center(child: Text('Pilih Program Studi'))
                : ref
                    .watch(concentrationsByProgramProvider(_selectedProgramId!))
                    .when(
                      data: (items) {
                        if (items.isEmpty) {
                          return const Center(
                            child: Text('Belum ada konsentrasi pada prodi ini.'),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return Card(
                              child: ListTile(
                                title: Text(item.name),
                                subtitle: Text(
                                  item.isActive ? 'Aktif' : 'Nonaktif',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(
                                      value: item.isActive,
                                      onChanged: (val) async {
                                        await _runAction(context, () async {
                                          await ref
                                              .read(masterRepositoryProvider)
                                              .updateConcentration(
                                                id: item.id,
                                                name: item.name,
                                                isActive: val,
                                              );
                                          ref.invalidate(
                                            concentrationsByProgramProvider(
                                              _selectedProgramId!,
                                            ),
                                          );
                                          ref.invalidate(
                                            activeConcentrationsByProgramProvider(
                                              _selectedProgramId!,
                                            ),
                                          );
                                        });
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () => _showConcentrationDialog(
                                        context,
                                        programId: _selectedProgramId!,
                                        existing: item,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (err, _) =>
                          Center(child: Text('Gagal memuat: $err')),
                    ),
          ),
        ],
      ),
    );
  }

  Future<void> _showConcentrationDialog(
    BuildContext context, {
    required String programId,
    Concentration? existing,
  }) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? 'Tambah Konsentrasi' : 'Edit Konsentrasi',
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Nama konsentrasi'),
            decoration: const InputDecoration(
              labelText: 'Nama Konsentrasi',
              hintText: 'Contoh: Software Engineer / Tidak Ada Konsentrasi',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      await _runAction(context, () async {
        final repo = ref.read(masterRepositoryProvider);
        if (existing == null) {
          await repo.createConcentration(
            studyProgramId: programId,
            name: controller.text,
          );
        } else {
          await repo.updateConcentration(
            id: existing.id,
            name: controller.text,
            isActive: existing.isActive,
          );
        }
        ref.invalidate(concentrationsByProgramProvider(programId));
        ref.invalidate(activeConcentrationsByProgramProvider(programId));
      });
    }
    controller.dispose();
  }
}

// =============================================================================
// Tab 3: Master Mata Kuliah
// =============================================================================
class _CoursesTab extends ConsumerStatefulWidget {
  const _CoursesTab();

  @override
  ConsumerState<_CoursesTab> createState() => _CoursesTabState();
}

class _CoursesTabState extends ConsumerState<_CoursesTab> {
  String? _programId;
  String? _concentrationId;
  int _cohortYear = DateTime.now().year;
  int _semester = 1;

  @override
  Widget build(BuildContext context) {
    final programsAsync = ref.watch(allStudyProgramsProvider);

    return Scaffold(
      floatingActionButton: (_programId != null && _concentrationId != null)
          ? FloatingActionButton.extended(
              onPressed: () => _showCourseDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Mata Kuliah'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                programsAsync.when(
                  data: (programs) {
                    if (programs.isEmpty) {
                      return const Text(
                        'Tambahkan Program Studi & Konsentrasi terlebih dahulu.',
                      );
                    }
                    if (_programId == null ||
                        !programs.any((p) => p.id == _programId)) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          setState(() {
                            _programId = programs.first.id;
                            _concentrationId = null;
                          });
                        }
                      });
                    }
                    return DropdownButtonFormField<String>(
                      initialValue: programs.any((p) => p.id == _programId)
                          ? _programId
                          : programs.first.id,
                      decoration: const InputDecoration(labelText: 'Program Studi'),
                      items: programs
                          .map((p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name),
                              ))
                          .toList(),
                      onChanged: (val) => setState(() {
                        _programId = val;
                        _concentrationId = null;
                      }),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Gagal memuat prodi: $err'),
                ),
                const SizedBox(height: 10),
                if (_programId != null)
                  ref
                      .watch(concentrationsByProgramProvider(_programId!))
                      .when(
                        data: (concentrations) {
                          if (concentrations.isEmpty) {
                            return const Text(
                              'Belum ada konsentrasi untuk program studi ini.',
                            );
                          }
                          if (_concentrationId == null ||
                              !concentrations
                                  .any((c) => c.id == _concentrationId)) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                setState(
                                  () => _concentrationId = concentrations.first.id,
                                );
                              }
                            });
                          }
                          return DropdownButtonFormField<String>(
                            initialValue: concentrations
                                    .any((c) => c.id == _concentrationId)
                                ? _concentrationId
                                : concentrations.first.id,
                            decoration:
                                const InputDecoration(labelText: 'Konsentrasi'),
                            items: concentrations
                                .map((c) => DropdownMenuItem(
                                      value: c.id,
                                      child: Text(c.name),
                                    ))
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _concentrationId = val),
                          );
                        },
                        loading: () => const LinearProgressIndicator(),
                        error: (err, _) =>
                            Text('Gagal memuat konsentrasi: $err'),
                      ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _cohortYear,
                        decoration: const InputDecoration(labelText: 'Angkatan'),
                        items: List.generate(
                          8,
                          (i) => DateTime.now().year - 5 + i,
                        )
                            .map((y) => DropdownMenuItem(
                                  value: y,
                                  child: Text('$y'),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _cohortYear = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _semester,
                        decoration: const InputDecoration(labelText: 'Semester'),
                        items: AppConstants.attendanceSemesters
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text('Semester $s'),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _semester = val);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: (_programId == null || _concentrationId == null)
                ? const Center(
                    child: Text('Pilih Prodi dan Konsentrasi untuk melihat mata kuliah.'),
                  )
                : _CourseList(
                    filter: CourseFilter(
                      studyProgramId: _programId!,
                      concentrationId: _concentrationId!,
                      cohortYear: _cohortYear,
                      semester: _semester,
                    ),
                    onEdit: (course) => _showCourseDialog(
                      context,
                      existing: course,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCourseDialog(
    BuildContext context, {
    Course? existing,
  }) async {
    final controller = TextEditingController(text: existing?.courseName ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? 'Tambah Mata Kuliah' : 'Edit Mata Kuliah',
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Nama mata kuliah'),
            decoration: const InputDecoration(
              labelText: 'Nama Mata Kuliah',
              hintText: 'Contoh: Pemrograman Web',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      final filter = CourseFilter(
        studyProgramId: _programId!,
        concentrationId: _concentrationId!,
        cohortYear: _cohortYear,
        semester: _semester,
      );
      await _runAction(context, () async {
        final repo = ref.read(masterRepositoryProvider);
        if (existing == null) {
          await repo.createCourse(
            studyProgramId: _programId!,
            concentrationId: _concentrationId!,
            cohortYear: _cohortYear,
            semester: _semester,
            courseName: controller.text,
          );
        } else {
          await repo.updateCourse(
            id: existing.id,
            courseName: controller.text,
            isActive: existing.isActive,
          );
        }
        ref.invalidate(coursesByFilterProvider(filter));
      });
    }
    controller.dispose();
  }
}

class _CourseList extends ConsumerWidget {
  const _CourseList({
    required this.filter,
    required this.onEdit,
  });

  final CourseFilter filter;
  final void Function(Course course) onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coursesAsync = ref.watch(coursesByFilterProvider(filter));
    return coursesAsync.when(
      data: (courses) {
        if (courses.isEmpty) {
          return const Center(
            child: Text('Belum ada mata kuliah untuk kombinasi ini.'),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
          itemCount: courses.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = courses[index];
            return Card(
              child: ListTile(
                title: Text(item.courseName),
                subtitle: Text(item.isActive ? 'Aktif' : 'Nonaktif'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: item.isActive,
                      onChanged: (val) async {
                        await _runAction(context, () async {
                          await ref.read(masterRepositoryProvider).updateCourse(
                                id: item.id,
                                courseName: item.courseName,
                                isActive: val,
                              );
                          ref.invalidate(coursesByFilterProvider(filter));
                        });
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => onEdit(item),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Gagal memuat: $err')),
    );
  }
}

Future<void> _runAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on PostgrestException catch (e) {
    if (!context.mounted) return;
    final msg = e.code == '23505'
        ? 'Data sudah ada (duplikat tidak diizinkan).'
        : 'Kesalahan database: ${e.message}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Terjadi kesalahan: $e')),
    );
  }
}
