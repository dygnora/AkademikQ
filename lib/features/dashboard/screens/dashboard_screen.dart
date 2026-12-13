import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../models/respondent_research_summary.dart';
import '../../../services/auth_service.dart';
import '../../../services/supabase_service.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../history/screens/history_screen.dart';
import '../../master_management/controllers/master_providers.dart';
import '../../master_management/screens/instruments_tab.dart';
import '../../master_management/screens/master_management_screen.dart';
import '../../respondents/screens/add_respondent_screen.dart';

final dashboardSummariesProvider =
    FutureProvider<List<RespondentResearchSummary>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final results = await Future.wait([
    client.from('v_respondent_research_data').select(),
    client
        .from('respondents')
        .select('id, created_at')
        .order('created_at', ascending: false),
  ]);

  final summaryRows = results[0];
  final orderRows = results[1];
  final orderIndexById = <String, int>{
    for (int i = 0; i < orderRows.length; i++) orderRows[i]['id'] as String: i,
  };

  final summaries = summaryRows
      .map((row) => RespondentResearchSummary.fromJson(row))
      .toList();
  summaries.sort((a, b) {
    final idxA = orderIndexById[a.respondentId] ?? 1 << 30;
    final idxB = orderIndexById[b.respondentId] ?? 1 << 30;
    return idxA.compareTo(idxB);
  });
  return summaries;
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _refreshAll(BuildContext context, WidgetRef ref) async {
    ref.invalidate(currentProfileProvider);
    ref.invalidate(dashboardSummariesProvider);
    ref.invalidate(allStudyProgramsProvider);
    ref.invalidate(activeStudyProgramsProvider);
    ref.invalidate(allConcentrationsProvider);
    ref.invalidate(coursesByFilterProvider);
    ref.invalidate(allInstrumentsProvider);
    try {
      await ref.read(dashboardSummariesProvider.future);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data dashboard diperbarui.'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat ulang: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final summariesAsync = ref.watch(dashboardSummariesProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                ),
              ),
              child: const Icon(
                Icons.school_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: Colors.white,
                    ),
                    children: [
                      TextSpan(text: 'Akademik'),
                      TextSpan(
                        text: 'Q',
                        style: TextStyle(color: Color(0xFFFDE68A)),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'Data Kuesioner Akademik',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: ref.watch(themeModeProvider) == ThemeMode.dark
                ? 'Mode Terang (Day)'
                : 'Mode Gelap (Night)',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              ref.watch(themeModeProvider) == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: () => _refreshAll(context, ref),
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
        onRefresh: () => _refreshAll(context, ref),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            profileAsync.when(
              data: (profile) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        child: Icon(
                          Icons.person_outline,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile?.fullName ?? 'Pengguna',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            StatusBadge(
                              label:
                                  profile?.role.dbValue.toUpperCase() ?? 'STAFF',
                              icon: profile?.isAdmin == true
                                  ? Icons.verified_user_outlined
                                  : Icons.assignment_ind_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: summariesAsync.when(
                skipLoadingOnRefresh: false,
                data: (items) => _StatsGrid(
                  key: ValueKey(items.length),
                  items: items,
                ),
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
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AddRespondentScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Tambah Responden'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HistoryScreen(),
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
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MasterManagementScreen(),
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
  const _StatsGrid({super.key, required this.items});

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

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: crossAxisCount == 3 ? 1.65 : 1.5,
          ),
          itemBuilder: (context, index) => cards[index],
        );
      },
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
