import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/validators/app_validators.dart';
import '../../../models/answer_option.dart';
import '../../../models/instrument.dart';
import '../../../models/question.dart';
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
        onPressed: () => _showInstrumentDialog(context, ref),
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
                          await _runDbAction(context, () async {
                            await ref
                                .read(assessmentRepositoryProvider)
                                .setInstrumentActive(
                                  instrumentId: item.id,
                                  isActive: val,
                                );
                            ref.invalidate(allInstrumentsProvider);
                          });
                        },
                      ),
                      PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') {
                            _showInstrumentDialog(context, ref, existing: item);
                          } else if (action == 'delete') {
                            _deleteInstrument(context, ref, item);
                          } else if (action == 'detail') {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    _InstrumentDetailScreen(instrument: item),
                              ),
                            );
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'detail',
                            child: Text('Kelola Pertanyaan & Pilihan'),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit Instrumen'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Hapus Instrumen'),
                          ),
                        ],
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

  Future<void> _showInstrumentDialog(
    BuildContext context,
    WidgetRef ref, {
    Instrument? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final versionCtrl = TextEditingController(text: existing?.version ?? '');
    final refTitleCtrl = TextEditingController(
      text: existing?.referenceTitle ?? '',
    );
    final doiCtrl = TextEditingController(text: existing?.referenceDoi ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Instrumen' : 'Edit Instrumen'),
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
      await _runDbAction(context, () async {
        final repo = ref.read(assessmentRepositoryProvider);
        if (existing == null) {
          await repo.createInstrument(
            name: nameCtrl.text,
            version: versionCtrl.text,
            referenceTitle: refTitleCtrl.text,
            referenceDoi: doiCtrl.text,
          );
        } else {
          await repo.updateInstrument(
            id: existing.id,
            name: nameCtrl.text,
            version: versionCtrl.text,
            referenceTitle: refTitleCtrl.text,
            referenceDoi: doiCtrl.text,
          );
        }
        ref.invalidate(allInstrumentsProvider);
      });
    }

    nameCtrl.dispose();
    versionCtrl.dispose();
    refTitleCtrl.dispose();
    doiCtrl.dispose();
  }

  Future<void> _deleteInstrument(
    BuildContext context,
    WidgetRef ref,
    Instrument item,
  ) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Hapus Instrumen',
      message: 'Hapus "${item.name} (v${item.version})"? '
          'Instrumen yang sudah memiliki data responden tidak dapat dihapus.',
    );
    if (confirmed != true || !context.mounted) return;

    await _runDbAction(context, () async {
      await ref.read(assessmentRepositoryProvider).deleteInstrument(item.id);
      ref.invalidate(allInstrumentsProvider);
    });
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

          final options = snapshot.data![0] as List<AnswerOption>;
          final questions = snapshot.data![1] as List<Question>;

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
                        : () => _showOptionDialog(
                              nextOrder: options.length + 1,
                            ),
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
                      subtitle: Text('Skor: ${o.scoreValue}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit Pilihan',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _showOptionDialog(
                              nextOrder: o.optionOrder,
                              existing: o,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus Pilihan',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteOption(o),
                          ),
                        ],
                      ),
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
                    onPressed: () => _showQuestionDialog(
                      nextOrder: questions.length + 1,
                    ),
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
                      title: Text(
                        q.questionText,
                        style: TextStyle(
                          color: q.isActive ? null : Colors.grey,
                        ),
                      ),
                      subtitle: Text(
                        'Kode: ${q.questionCode}'
                        '${q.dimension != null ? ' • ${q.dimension}' : ''}'
                        '${q.isReverseScored ? ' • Reverse' : ''}'
                        '${q.isActive ? '' : ' • Nonaktif'}',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') {
                            _showQuestionDialog(
                              nextOrder: q.questionOrder,
                              existing: q,
                            );
                          } else if (action == 'toggle') {
                            _toggleQuestionActive(q);
                          } else if (action == 'delete') {
                            _deleteQuestion(q);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit Pertanyaan'),
                          ),
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(
                              q.isActive ? 'Nonaktifkan' : 'Aktifkan',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Hapus Pertanyaan'),
                          ),
                        ],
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

  Future<void> _showOptionDialog({
    required int nextOrder,
    AnswerOption? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final labelCtrl = TextEditingController(text: existing?.optionLabel ?? '');
    final scoreCtrl = TextEditingController(
      text: existing != null ? existing.scoreValue.toString() : '',
    );
    final orderCtrl = TextEditingController(
      text: (existing?.optionOrder ?? nextOrder).toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? 'Tambah Pilihan Jawaban' : 'Edit Pilihan Jawaban',
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: orderCtrl,
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  if (n == null || n < 1) return 'Urutan minimal 1';
                  return null;
                },
                decoration: const InputDecoration(labelText: 'Urutan'),
              ),
              const SizedBox(height: 10),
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
      await _runDbAction(context, () async {
        final repo = ref.read(assessmentRepositoryProvider);
        if (existing == null) {
          await repo.createAnswerOption(
            instrumentId: widget.instrument.id,
            optionLabel: labelCtrl.text,
            scoreValue: double.parse(scoreCtrl.text.trim()),
            optionOrder: int.parse(orderCtrl.text.trim()),
          );
        } else {
          await repo.updateAnswerOption(
            id: existing.id,
            optionLabel: labelCtrl.text,
            scoreValue: double.parse(scoreCtrl.text.trim()),
            optionOrder: int.parse(orderCtrl.text.trim()),
          );
        }
        setState(() => _reloadTick++);
      });
    }
    labelCtrl.dispose();
    scoreCtrl.dispose();
    orderCtrl.dispose();
  }

  Future<void> _deleteOption(AnswerOption option) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Hapus Pilihan Jawaban',
      message: 'Hapus pilihan "${option.optionLabel}"?',
    );
    if (confirmed != true || !mounted) return;

    await _runDbAction(context, () async {
      await ref
          .read(assessmentRepositoryProvider)
          .deleteAnswerOption(option.id);
      setState(() => _reloadTick++);
    });
  }

  Future<void> _showQuestionDialog({
    required int nextOrder,
    Question? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController(
      text: existing?.questionCode ?? 'Q$nextOrder',
    );
    final orderCtrl = TextEditingController(
      text: (existing?.questionOrder ?? nextOrder).toString(),
    );
    final textCtrl = TextEditingController(text: existing?.questionText ?? '');
    final dimCtrl = TextEditingController(text: existing?.dimension ?? '');
    bool isReverse = existing?.isReverseScored ?? false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Pertanyaan' : 'Edit Pertanyaan',
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: codeCtrl,
                          validator: (v) =>
                              AppValidators.requiredText(v, fieldName: 'Kode'),
                          decoration: const InputDecoration(
                            labelText: 'Kode',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 90,
                        child: TextFormField(
                          controller: orderCtrl,
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 1) return 'Min 1';
                            return null;
                          },
                          decoration: const InputDecoration(
                            labelText: 'Urutan',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: textCtrl,
                    maxLines: 3,
                    validator: (v) => AppValidators.requiredText(
                      v,
                      fieldName: 'Teks pertanyaan',
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Redaksi Pertanyaan',
                    ),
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
      await _runDbAction(context, () async {
        final repo = ref.read(assessmentRepositoryProvider);
        if (existing == null) {
          await repo.createQuestion(
            instrumentId: widget.instrument.id,
            questionCode: codeCtrl.text,
            questionText: textCtrl.text,
            dimension: dimCtrl.text,
            questionOrder: int.parse(orderCtrl.text.trim()),
            isReverseScored: isReverse,
          );
        } else {
          await repo.updateQuestion(
            id: existing.id,
            questionCode: codeCtrl.text,
            questionText: textCtrl.text,
            dimension: dimCtrl.text,
            questionOrder: int.parse(orderCtrl.text.trim()),
            isReverseScored: isReverse,
            isActive: existing.isActive,
          );
        }
        setState(() => _reloadTick++);
      });
    }
    codeCtrl.dispose();
    orderCtrl.dispose();
    textCtrl.dispose();
    dimCtrl.dispose();
  }

  Future<void> _toggleQuestionActive(Question q) async {
    await _runDbAction(context, () async {
      await ref.read(assessmentRepositoryProvider).updateQuestion(
            id: q.id,
            questionCode: q.questionCode,
            questionText: q.questionText,
            dimension: q.dimension,
            questionOrder: q.questionOrder,
            isReverseScored: q.isReverseScored,
            isActive: !q.isActive,
          );
      setState(() => _reloadTick++);
    });
  }

  Future<void> _deleteQuestion(Question q) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Hapus Pertanyaan',
      message: 'Hapus pertanyaan "${q.questionCode}"? '
          'Jika sudah pernah dijawab responden, gunakan Nonaktifkan agar data historis tidak rusak.',
    );
    if (confirmed != true || !mounted) return;

    await _runDbAction(context, () async {
      await ref.read(assessmentRepositoryProvider).deleteQuestion(q.id);
      setState(() => _reloadTick++);
    });
  }
}

Future<bool?> _confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
}

Future<void> _runDbAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on PostgrestException catch (e) {
    if (!context.mounted) return;
    final msg = switch (e.code) {
      '23505' => 'Kode/urutan/nama sudah digunakan (duplikat tidak diizinkan).',
      '23503' =>
        'Data tidak dapat dihapus karena sudah digunakan pada jawaban responden. Nonaktifkan saja bila tidak ingin dipakai lagi.',
      _ => 'Kesalahan database: ${e.message}',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Terjadi kesalahan: $e')),
    );
  }
}
