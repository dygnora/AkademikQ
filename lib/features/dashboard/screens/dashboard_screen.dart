import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/respondent_research_summary.dart';
import '../../../services/auth_service.dart';
import '../../../services/supabase_service.dart';

final dashboardSummariesProvider =
    FutureProvider<List<RespondentResearchSummary>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client.from('v_respondent_research_data').select();
  return rows
      .map((row) => RespondentResearchSummary.fromJson(row))
      .toList();
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final summariesAsync = ref.watch(dashboardSummariesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: () => ref.invalidate(dashboardSummariesProvider),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: () => ref.read(authServiceProvider).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSummariesProvider);
          await ref.read(dashboardSummariesProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            profileAsync.when(
              data: (profile) => Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(profile?.fullName ?? 'Pengguna'),
                  subtitle: Text(
                    'Peran: ${profile?.role.dbValue.toUpperCase() ?? '-'}',
                  ),
                ),
              ),
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            summariesAsync.when(
              data: (items) => _StatsGrid(items: items),
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Gagal memuat ringkasan data: $err'),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Form Tambah Responden akan diimplementasikan pada tahap berikutnya.',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Tambah Responden'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Riwayat Responden akan diimplementasikan pada tahap berikutnya.',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.history),
              label: const Text('Riwayat Responden'),
            ),
            if (profileAsync.value?.isAdmin == true) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Pengelolaan Master akan diimplementasikan pada tahap berikutnya.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.tune),
                label: const Text('Pengelolaan Master Data'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.items});

  final List<RespondentResearchSummary> items;

  @override
  Widget build(BuildContext context) {
    final totalRespondents = items.length;
    final assessmentDone = items
        .where((e) => e.assessmentStatus?.isLocked == true)
        .length;
    final gpaSaved = items.where((e) => e.gpa != null).length;
    final attNotStarted = items
        .where((e) =>
            e.attendanceCompletionStatus == AttendanceStatus.notStarted)
        .length;
    final attInProgress = items
        .where((e) =>
            e.attendanceCompletionStatus == AttendanceStatus.inProgress)
        .length;
    final attComplete = items
        .where((e) =>
            e.attendanceCompletionStatus == AttendanceStatus.complete)
        .length;

    final cards = [
      _StatTile(
        label: 'Total Responden',
        value: '$totalRespondents',
        icon: Icons.groups_outlined,
        color: Colors.indigo,
      ),
      _StatTile(
        label: 'Self Assessment Selesai',
        value: '$assessmentDone',
        icon: Icons.assignment_turned_in_outlined,
        color: Colors.teal,
      ),
      _StatTile(
        label: 'IPK Tersimpan',
        value: '$gpaSaved',
        icon: Icons.grade_outlined,
        color: Colors.blue,
      ),
      _StatTile(
        label: 'Absensi Belum Diisi',
        value: '$attNotStarted',
        icon: Icons.hourglass_empty,
        color: Colors.grey,
      ),
      _StatTile(
        label: 'Absensi Sebagian',
        value: '$attInProgress',
        icon: Icons.pending_actions_outlined,
        color: Colors.orange,
      ),
      _StatTile(
        label: 'Absensi Lengkap',
        value: '$attComplete',
        icon: Icons.verified_outlined,
        color: Colors.green,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.55,
      ),
      itemBuilder: (context, index) => cards[index],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                ),
              ],
            ),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
