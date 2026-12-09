import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/validators/app_validators.dart';
import '../../master_management/controllers/master_providers.dart';
import '../../self_assessment/screens/self_assessment_screen.dart';
import '../controllers/add_respondent_controller.dart';

class AddRespondentScreen extends ConsumerStatefulWidget {
  const AddRespondentScreen({super.key});

  @override
  ConsumerState<AddRespondentScreen> createState() =>
      _AddRespondentScreenState();
}

class _AddRespondentScreenState extends ConsumerState<AddRespondentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _cohortController = TextEditingController(
    text: DateTime.now().year.toString(),
  );

  ClassType _classType = ClassType.reguler;
  String? _studyProgramId;
  String? _concentrationId;
  bool _consentObtained = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _cohortController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_studyProgramId == null || _concentrationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih Program Studi dan Konsentrasi terlebih dahulu.'),
        ),
      );
      return;
    }

    if (!_consentObtained) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Persetujuan responden wajib diperoleh sebelum menyimpan data.',
          ),
        ),
      );
      return;
    }

    final created = await ref
        .read(addRespondentControllerProvider.notifier)
        .submit(
          fullName: _nameController.text,
          nim: _nimController.text,
          classType: _classType,
          studyProgramId: _studyProgramId!,
          concentrationId: _concentrationId!,
          cohortYear: int.parse(_cohortController.text.trim()),
          consentObtained: _consentObtained,
        );

    if (created != null && mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Responden Tersimpan'),
          content: Text(
            'Identitas ${created.fullName} (${created.respondentCode}) berhasil disimpan.\n\n'
            'Lanjutkan ke Tahap 2 (Self Assessment)?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text('Nanti / Dashboard'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => SelfAssessmentScreen(respondent: created),
                  ),
                );
              },
              child: const Text('Mulai Self Assessment'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(addRespondentControllerProvider);
    final programsAsync = ref.watch(activeStudyProgramsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Responden')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (formState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  formState.errorMessage!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  AppValidators.requiredText(v, fieldName: 'Nama lengkap'),
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap Mahasiswa',
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nimController,
              validator: AppValidators.nim,
              decoration: const InputDecoration(
                labelText: 'NIM',
                hintText: 'Masukkan NIM sebagai teks unik',
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<ClassType>(
              initialValue: _classType,
              decoration: const InputDecoration(labelText: 'Kelas'),
              items: ClassType.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.dbValue),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _classType = val);
              },
            ),
            const SizedBox(height: 14),
            programsAsync.when(
              data: (programs) {
                if (programs.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Belum ada Program Studi aktif. Tambahkan melalui Pengelolaan Master Data.',
                      ),
                    ),
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue:
                      programs.any((p) => p.id == _studyProgramId)
                          ? _studyProgramId
                          : null,
                  decoration: const InputDecoration(labelText: 'Program Studi'),
                  items: programs
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name),
                        ),
                      )
                      .toList(),
                  validator: (v) =>
                      v == null ? 'Program studi wajib dipilih' : null,
                  onChanged: (val) => setState(() {
                    _studyProgramId = val;
                    _concentrationId = null;
                  }),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Gagal memuat program studi: $err'),
            ),
            const SizedBox(height: 14),
            if (_studyProgramId != null)
              ref
                  .watch(activeConcentrationsByProgramProvider(_studyProgramId!))
                  .when(
                    data: (concentrations) {
                      if (concentrations.isEmpty) {
                        return const Card(
                          child: Padding(
                            padding: EdgeInsets.all(14),
                            child: Text(
                              'Belum ada Konsentrasi aktif untuk Program Studi ini.',
                            ),
                          ),
                        );
                      }
                      return DropdownButtonFormField<String>(
                        initialValue:
                            concentrations.any((c) => c.id == _concentrationId)
                                ? _concentrationId
                                : null,
                        decoration:
                            const InputDecoration(labelText: 'Konsentrasi'),
                        items: concentrations
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            )
                            .toList(),
                        validator: (v) =>
                            v == null ? 'Konsentrasi wajib dipilih' : null,
                        onChanged: (val) =>
                            setState(() => _concentrationId = val),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (err, _) => Text('Gagal memuat konsentrasi: $err'),
                  ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _cohortController,
              keyboardType: TextInputType.number,
              validator: AppValidators.cohortYear,
              decoration: const InputDecoration(
                labelText: 'Angkatan (Tahun)',
                hintText: 'Contoh: 2023',
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: CheckboxListTile(
                value: _consentObtained,
                onChanged: (val) =>
                    setState(() => _consentObtained = val ?? false),
                title: const Text('Persetujuan Responden'),
                subtitle: const Text(
                  'Responden telah mendapat penjelasan penelitian dan bersedia diwawancarai.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: formState.isSubmitting ? null : _submit,
              icon: formState.isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                formState.isSubmitting
                    ? 'Menyimpan...'
                    : 'Simpan Identitas Responden',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
