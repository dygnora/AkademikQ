import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/validators/app_validators.dart';
import '../../../models/instrument.dart';
import '../../../repositories/assessment_repository.dart';

final allInstrumentsProvider = FutureProvider<List<Instrument>>((ref) async {
  return ref.watch(assessmentRepositoryProvider).fetchAllInstruments();
});

class InstrumentsTab extends ConsumerWidget {
  const InstrumentsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final instrumentsAsync = ref.watch(allInstrumentsProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddInstrumentDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Instrumen'),
      ),
      body: instrumentsAsync.when(
        data: (instruments) {
          if (instruments.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada instrumen Self Assessment. Tambahkan instrumen resmi setelah versi final ditetapkan peneliti.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: instruments.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = instruments[index];
              return Card(
                child: ListTile(
                  title: Text('${item.name} (v${item.version})'),
                  subtitle: Text(
                    item.isActive ? 'Aktif digunakan' : 'Nonaktif',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: item.isActive,
                        onChanged: (val) async {
                          try {
                            await ref
                                .read(assessmentRepositoryProvider)
                                .setInstrumentActive(
                                  instrumentId: item.id,
                                  isActive: val,
                                );
                            ref.invalidate(allInstrumentsProvider);
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Gagal mengubah status: $e')),
                              );
                            }
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Kelola Pertanyaan & Pilihan',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _InstrumentDetailScreen(instrument: item),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _InstrumentDetailScreen(instrument: item),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Gagal memuat instrumen: $err')),
      ),
    );
  }

  Future<void> _showAddInstrumentDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final versionCtrl = TextEditingController();
    final refTitleCtrl = TextEditingController();
    final doiCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Instrumen'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  validator: (v) =>
                      AppValidators.requiredText(v, fieldName: 'Nama instrumen'),
                  decoration: const InputDecoration(labelText: 'Nama Instrumen'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: versionCtrl,
                  validator: (v) =>
                      AppValidators.requiredText(v, fieldName: 'Versi'),
                  decoration: const InputDecoration(
                    labelText: 'Versi',
                    hintText: 'Contoh: 1.0',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: refTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Judul Referensi (Opsional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: doiCtrl,
                  decoration: const InputDecoration(
                    labelText: 'DOI Referensi (Opsional)',
                  ),
                ),
              ],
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
      try {
        await ref.read(assessmentRepositoryProvider).createInstrument(
              name: nameCtrl.text,
              version: versionCtrl.text,
              referenceTitle: refTitleCtrl.text,
              referenceDoi: doiCtrl.text,
            );
        ref.invalidate(allInstrumentsProvider);
      } on PostgrestException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan: ${e.message}')),
          );
        }
      }
    }

    nameCtrl.dispose();
    versionCtrl.dispose();
    refTitleCtrl.dispose();
    doiCtrl.dispose();
  }
}

class _InstrumentDetailScreen extends ConsumerStatefulWidget {
  const _InstrumentDetailScreen({required this.instrument});

  final Instrument instrument;

  @override
  ConsumerState<_InstrumentDetailScreen> createState() =>
      _InstrumentDetailScreenState();
}

class _InstrumentDetailScreenState
    extends ConsumerState<_InstrumentDetailScreen> {
  int _reloadTick = 0;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(assessmentRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.instrument.name} (v${widget.instrument.version})'),
      ),
      body: FutureBuilder(
        key: ValueKey(_reloadTick),
        future: Future.wait([
          repo.fetchAnswerOptions(widget.instrument.id),
          repo.fetchQuestions(widget.instrument.id, activeOnly: false),
        ]),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }

          final options = snapshot.data![0] as List;
          final questions = snapshot.data![1] as List;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Pilihan Jawaban (${options.length}/4)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    onPressed: options.length >= 4
                        ? null
                        : () => _addOption(options.length + 1),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Pilihan'),
                  ),
                ],
              ),
              if (options.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Belum ada pilihan jawaban skala Likert.'),
                  ),
                )
              else
                ...options.map(
                  (o) => Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${o.optionOrder}')),
                      title: Text(o.optionLabel),
                      trailing: Text('Skor: ${o.scoreValue}'),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daftar Pertanyaan (${questions.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    onPressed: () => _addQuestion(questions.length + 1),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Pertanyaan'),
                  ),
                ],
              ),
              if (questions.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Belum ada pertanyaan untuk instrumen ini.'),
                  ),
                )
              else
                ...questions.map(
                  (q) => Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${q.questionOrder}')),
                      title: Text(q.questionText),
                      subtitle: Text(
                        'Kode: ${q.questionCode}'
                        '${q.dimension != null ? ' • ${q.dimension}' : ''}'
                        '${q.isReverseScored ? ' • Reverse' : ''}',
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _addOption(int nextOrder) async {
    final formKey = GlobalKey<FormState>();
    final labelCtrl = TextEditingController();
    final scoreCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tambah Pilihan Urutan #$nextOrder'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: labelCtrl,
                validator: (v) =>
                    AppValidators.requiredText(v, fieldName: 'Label pilihan'),
                decoration: const InputDecoration(labelText: 'Label Pilihan'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: scoreCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || double.tryParse(v.trim()) == null) {
                    return 'Masukkan nilai skor numerik';
                  }
                  return null;
                },
                decoration: const InputDecoration(labelText: 'Nilai Skor'),
              ),
            ],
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
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      await ref.read(assessmentRepositoryProvider).createAnswerOption(
            instrumentId: widget.instrument.id,
            optionLabel: labelCtrl.text,
            scoreValue: double.parse(scoreCtrl.text.trim()),
            optionOrder: nextOrder,
          );
      setState(() => _reloadTick++);
    }
    labelCtrl.dispose();
    scoreCtrl.dispose();
  }

  Future<void> _addQuestion(int nextOrder) async {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController(text: 'Q$nextOrder');
    final textCtrl = TextEditingController();
    final dimCtrl = TextEditingController();
    bool isReverse = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Tambah Pertanyaan #$nextOrder'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: codeCtrl,
                    validator: (v) =>
                        AppValidators.requiredText(v, fieldName: 'Kode'),
                    decoration: const InputDecoration(labelText: 'Kode Pertanyaan'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: textCtrl,
                    maxLines: 3,
                    validator: (v) =>
                        AppValidators.requiredText(v, fieldName: 'Teks pertanyaan'),
                    decoration: const InputDecoration(labelText: 'Redaksi Pertanyaan'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: dimCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Dimensi (Opsional)',
                    ),
                  ),
                  CheckboxListTile(
                    value: isReverse,
                    onChanged: (v) =>
                        setDialogState(() => isReverse = v ?? false),
                    title: const Text('Reverse-scored'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await ref.read(assessmentRepositoryProvider).createQuestion(
            instrumentId: widget.instrument.id,
            questionCode: codeCtrl.text,
            questionText: textCtrl.text,
            dimension: dimCtrl.text,
            questionOrder: nextOrder,
            isReverseScored: isReverse,
          );
      setState(() => _reloadTick++);
    }
    codeCtrl.dispose();
    textCtrl.dispose();
    dimCtrl.dispose();
  }
}
