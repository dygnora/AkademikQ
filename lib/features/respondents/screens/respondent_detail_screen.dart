import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/respondent.dart';
import '../../../repositories/assessment_repository.dart';
import '../../../repositories/master_repository.dart';
import '../../../repositories/respondent_repository.dart';
import '../../attendance/controllers/attendance_providers.dart';
import '../../attendance/screens/attendance_screen.dart';
import '../../self_assessment/screens/self_assessment_screen.dart';

class RespondentDetailScreen extends ConsumerWidget {
  const RespondentDetailScreen({
    super.key,
    required this.respondentId,
  });

  final String respondentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Responden')),
      body: FutureBuilder(
        future: Future.wait([
          ref.read(respondentRepositoryProvider).fetchById(respondentId),
          ref.read(assessmentRepositoryProvider).fetchSubmissionByRespondent(
                respondentId,
              ),
          ref.read(masterRepositoryProvider).fetchStudyPrograms(),
          ref.read(masterRepositoryProvider).fetchConcentrations(),
        ]),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat detail: ${snapshot.error}'));
          }

          final respondent = snapshot.data![0] as Respondent?;
          if (respondent == null) {
            return const Center(child: Text('Responden tidak ditemukan.'));
          }

          final submission = snapshot.data![1] as dynamic;
          final programs = snapshot.data![2] as List;
          final concentrations = snapshot.data![3] as List;

          final prodiName = programs
                  .where((p) => p.id == respondent.studyProgramId)
                  .firstOrNull
                  ?.name ??
              '-';
          final concName = concentrations
                  .where((c) => c.id == respondent.concentrationId)
                  .firstOrNull
                  ?.name ??
              '-';

          final attendanceAsync =
              ref.watch(respondentAttendanceOverviewProvider(respondent.id));

          final isLocked = submission?.isLocked == true;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        respondent.fullName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text('Kode: ${respondent.respondentCode}'),
                      Text('NIM: ${respondent.nim}'),
                      Text('Kelas: ${respondent.classType.dbValue}'),
                      Text('Program Studi: $prodiName'),
                      Text('Konsentrasi: $concName'),
                      Text('Angkatan: ${respondent.cohortYear}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Self Assessment & IPK',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Chip(
                            label: Text(
                              isLocked
                                  ? 'TERKUNCI'
                                  : submission != null
                                      ? 'DRAFT'
                                      : 'BELUM DIISI',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'IPK: ${submission?.gpa != null ? (submission.gpa as double).toStringAsFixed(2) : '-'}',
                      ),
                      const SizedBox(height: 12),
                      if (!isLocked)
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    SelfAssessmentScreen(respondent: respondent),
                              ),
                            );
                          },
                          icon: const Icon(Icons.assignment_outlined),
                          label: Text(
                            submission == null
                                ? 'Mulai Self Assessment'
                                : 'Lanjutkan Self Assessment',
                          ),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    SelfAssessmentScreen(respondent: respondent),
                              ),
                            );
                          },
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Lihat Jawaban (Terkunci)'),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: attendanceAsync.when(
                    data: (overview) {
                      final avg = overview.averageScore;
                      final isFinal = overview.isAllComplete && avg != null;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Absensi Semester 1–4',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          ...AppConstants.attendanceSemesters.map((sem) {
                            final st = overview.statusBySemester[sem] ??
                                AttendanceStatus.notStarted;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Semester $sem'),
                                  Text(
                                    st.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          const Divider(height: 20),
                          Text(
                            isFinal
                                ? 'Rata-rata Final: ${avg.toStringAsFixed(2)}'
                                : avg != null
                                    ? 'Rata-rata Sementara: ${avg.toStringAsFixed(2)} (Belum Final)'
                                    : 'Belum ada data absensi.',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      AttendanceScreen(respondent: respondent),
                                ),
                              );
                            },
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Isi / Lengkapi Absensi'),
                          ),
                        ],
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (err, _) => Text('Gagal memuat absensi: $err'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
