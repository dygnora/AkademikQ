import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/validators/app_validators.dart';
import '../../../models/attendance_record.dart';
import '../../../models/course.dart';
import '../../../models/respondent.dart';
import '../../../repositories/attendance_repository.dart';
import '../../../repositories/master_repository.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../master_management/controllers/master_providers.dart';
import '../controllers/attendance_providers.dart';

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({
    super.key,
    required this.respondent,
  });

  final Respondent respondent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync =
        ref.watch(respondentAttendanceOverviewProvider(respondent.id));

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Absensi'),
              Text(
                respondent.fullName,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.normal,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: () {
                ref.invalidate(
                  respondentAttendanceOverviewProvider(respondent.id),
                );
                ref.invalidate(coursesByFilterProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Data absensi dimuat ulang.'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Sem 1'),
              Tab(text: 'Sem 2'),
              Tab(text: 'Sem 3'),
              Tab(text: 'Sem 4'),
            ],
          ),
        ),
        body: overviewAsync.when(
          data: (overview) => Column(
            children: [
              _AttendanceSummaryBanner(overview: overview),
              Expanded(
                child: TabBarView(
                  children: AppConstants.attendanceSemesters
                      .map(
                        (sem) => _SemesterAttendanceTab(
                          respondent: respondent,
                          semester: sem,
                          semesterStatus: overview.statusBySemester[sem] ??
                              AttendanceStatus.notStarted,
                          recordsByCourseId: overview.recordsByCourseId,
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Gagal memuat absensi: $err')),
        ),
      ),
    );
  }
}

class _AttendanceSummaryBanner extends StatelessWidget {
  const _AttendanceSummaryBanner({required this.overview});

  final RespondentAttendanceOverview overview;

  @override
  Widget build(BuildContext context) {
    final avg = overview.averageScore;
    final isFinal = overview.isAllComplete && avg != null;
    final completedCount = overview.statusBySemester.values
        .where((s) => s == AttendanceStatus.complete)
        .length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: isFinal
          ? Colors.green.withValues(alpha: 0.14)
          : Colors.amber.withValues(alpha: 0.14),
      child: Row(
        children: [
          Icon(
            isFinal ? Icons.verified_outlined : Icons.pending_actions_outlined,
            color: isFinal ? Colors.green.shade700 : Colors.amber.shade800,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFinal
                      ? 'Rata-rata Final: ${avg.toStringAsFixed(2)}'
                      : avg != null
                          ? 'Rata-rata Sementara: ${avg.toStringAsFixed(2)} (Belum Final)'
                          : 'Belum ada skor absensi tercatat',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Semester lengkap: $completedCount / 4 • Total MK tercatat: ${overview.recordsByCourseId.length}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SemesterAttendanceTab extends ConsumerWidget {
  const _SemesterAttendanceTab({
    required this.respondent,
    required this.semester,
    required this.semesterStatus,
    required this.recordsByCourseId,
  });

  final Respondent respondent;
  final int semester;
  final AttendanceStatus semesterStatus;
  final Map<String, AttendanceRecord> recordsByCourseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = CourseFilter(
      studyProgramId: respondent.studyProgramId,
      concentrationId: respondent.concentrationId,
      cohortYear: respondent.cohortYear,
      semester: semester,
      activeOnly: true,
    );
    final coursesAsync = ref.watch(coursesByFilterProvider(filter));

    return coursesAsync.when(
      data: (courses) {
        final filledCount = courses
            .where((c) => recordsByCourseId.containsKey(c.id))
            .length;
        final missingCount = courses.length - filledCount;
        final canMarkComplete = courses.isNotEmpty && missingCount == 0;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Chip(
                  avatar: Icon(
                    semesterStatus == AttendanceStatus.complete
                        ? Icons.check_circle
                        : Icons.timelapse,
                    size: 18,
                  ),
                  label: Text('Status Sem $semester: ${semesterStatus.label}'),
                ),
                TextButton.icon(
                  onPressed: () => _addCourseInline(context, ref, filter),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah MK'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (courses.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Belum ada Master Mata Kuliah untuk kombinasi Prodi, Konsentrasi, Angkatan, dan Semester ini. '
                    'Ketuk "+ Tambah MK" untuk menambahkannya.',
                  ),
                ),
              )
            else ...[
              if (missingCount > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    color: Colors.orange.withValues(alpha: 0.14),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Terisi $filledCount dari ${courses.length} mata kuliah. '
                        'Simpan skor seluruh mata kuliah sebelum menandai Semester $semester lengkap.',
                      ),
                    ),
                  ),
                ),
              ...courses.map(
                (course) => _CourseScoreCard(
                  respondent: respondent,
                  course: course,
                  existingRecord: recordsByCourseId[course.id],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (semesterStatus != AttendanceStatus.complete)
              FilledButton.icon(
                onPressed: canMarkComplete
                    ? () => _setSemesterStatus(
                          context,
                          ref,
                          AttendanceStatus.complete,
                        )
                    : null,
                icon: const Icon(Icons.check_circle_outline),
                label: Text(
                  canMarkComplete
                      ? 'Tandai Semester $semester Lengkap'
                      : 'Lengkapi Semua MK ($filledCount/${courses.length})',
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: () => _setSemesterStatus(
                  context,
                  ref,
                  AttendanceStatus.inProgress,
                ),
                icon: const Icon(Icons.edit_outlined),
                label: Text('Ubah Status Semester $semester ke Sebagian'),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Gagal memuat mata kuliah: $err')),
    );
  }

  Future<void> _setSemesterStatus(
    BuildContext context,
    WidgetRef ref,
    AttendanceStatus target,
  ) async {
    try {
      await ref.read(attendanceRepositoryProvider).upsertSemesterStatus(
            respondentId: respondent.id,
            semester: semester,
            status: target,
          );
      ref.invalidate(respondentAttendanceOverviewProvider(respondent.id));
      ref.invalidate(dashboardSummariesProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui status: $e')),
        );
      }
    }
  }

  Future<void> _addCourseInline(
    BuildContext context,
    WidgetRef ref,
    CourseFilter filter,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tambah Mata Kuliah (Sem $semester)'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameCtrl,
            autofocus: true,
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Nama mata kuliah'),
            decoration: const InputDecoration(
              labelText: 'Nama Mata Kuliah',
              hintText: 'Contoh: Basis Data',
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
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan ke Master'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      try {
        await ref.read(masterRepositoryProvider).createCourse(
              studyProgramId: respondent.studyProgramId,
              concentrationId: respondent.concentrationId,
              cohortYear: respondent.cohortYear,
              semester: semester,
              courseName: nameCtrl.text,
            );
        // If this semester was already marked COMPLETE, revert to IN_PROGRESS
        // because a new unscored course was just added.
        if (semesterStatus == AttendanceStatus.complete) {
          await ref.read(attendanceRepositoryProvider).upsertSemesterStatus(
                respondentId: respondent.id,
                semester: semester,
                status: AttendanceStatus.inProgress,
              );
          ref.invalidate(respondentAttendanceOverviewProvider(respondent.id));
          ref.invalidate(dashboardSummariesProvider);
        }
        ref.invalidate(coursesByFilterProvider);
      } on PostgrestException catch (e) {
        if (context.mounted) {
          final msg = e.code == '23505'
              ? 'Mata kuliah sudah ada di Master.'
              : 'Gagal menambah mata kuliah: ${e.message}';
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        }
      }
    }
    nameCtrl.dispose();
  }
}

class _CourseScoreCard extends ConsumerStatefulWidget {
  const _CourseScoreCard({
    required this.respondent,
    required this.course,
    this.existingRecord,
  });

  final Respondent respondent;
  final Course course;
  final AttendanceRecord? existingRecord;

  @override
  ConsumerState<_CourseScoreCard> createState() => _CourseScoreCardState();
}

class _CourseScoreCardState extends ConsumerState<_CourseScoreCard> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _scoreCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _scoreCtrl = TextEditingController(
      text: widget.existingRecord != null
          ? widget.existingRecord!.attendanceScore.toStringAsFixed(2)
          : '',
    );
  }

  @override
  void didUpdateWidget(covariant _CourseScoreCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.existingRecord?.attendanceScore !=
            widget.existingRecord?.attendanceScore &&
        widget.existingRecord != null) {
      _scoreCtrl.text =
          widget.existingRecord!.attendanceScore.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _scoreCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveScore() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final score = double.parse(_scoreCtrl.text.trim().replaceAll(',', '.'));
      await ref.read(attendanceRepositoryProvider).upsertAttendanceRecord(
            respondent: widget.respondent,
            course: widget.course,
            score: score,
          );
      ref.invalidate(
        respondentAttendanceOverviewProvider(widget.respondent.id),
      );
      ref.invalidate(dashboardSummariesProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan skor: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.course.courseName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (widget.existingRecord != null) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Colors.green.shade600,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Tersimpan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade600,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _scoreCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: AppValidators.attendanceScore,
                      decoration: const InputDecoration(
                        labelText: 'Skor Absensi (0–100)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(88, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    onPressed: _isSaving ? null : _saveScore,
                    child: _isSaving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Simpan',
                            maxLines: 1,
                            softWrap: false,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
