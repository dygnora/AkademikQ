import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/validators/app_validators.dart';
import '../../../models/respondent.dart';
import '../../../repositories/respondent_repository.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../master_management/controllers/master_providers.dart';

class EditRespondentScreen extends ConsumerStatefulWidget {
  const EditRespondentScreen({
    super.key,
    required this.respondent,
    required this.hasAttendanceRecords,
  });

  final Respondent respondent;
  final bool hasAttendanceRecords;

  @override
  ConsumerState<EditRespondentScreen> createState() =>
      _EditRespondentScreenState();
}

class _EditRespondentScreenState extends ConsumerState<EditRespondentScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _nimController;
  late final TextEditingController _cohortController;

  late ClassType _classType;
  late String _studyProgramId;
  String? _concentrationId;
  late bool _consentObtained;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.respondent.fullName);
    _nimController = TextEditingController(text: widget.respondent.nim);
    _cohortController = TextEditingController(
      text: widget.respondent.cohortYear.toString(),
    );
    _classType = widget.respondent.classType;
    _studyProgramId = widget.respondent.studyProgramId;
    _concentrationId = widget.respondent.concentrationId;
    _consentObtained = widget.respondent.consentObtained;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _cohortController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    if (_concentrationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih Konsentrasi terlebih dahulu.')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(respondentRepositoryProvider);
      final nimText = _nimController.text.trim();
      if (nimText != widget.respondent.nim) {
        final duplicate = await repo.existsByNim(
          nimText,
          excludeId: widget.respondent.id,
        );
        if (duplicate) {
          setState(() {
            _isSaving = false;
            _errorMessage = 'NIM "$nimText" sudah digunakan responden lain.';
          });
          return;
        }
      }

      await repo.updateRespondent(
        id: widget.respondent.id,
        fullName: _nameController.text,
        nim: nimText,
        classType: _classType,
        studyProgramId: _studyProgramId,
        concentrationId: _concentrationId!,
        cohortYear: int.parse(_cohortController.text.trim()),
        consentObtained: _consentObtained,
      );

      ref.invalidate(dashboardSummariesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data responden berhasil diperbarui.')),
      );
      Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      setState(() {
        _isSaving = false;
        _errorMessage = e.code == '23505'
            ? 'NIM sudah terdaftar pada responden lain.'
            : 'Gagal memperbarui data: ${e.message}';
      });
    } catch (_) {
      setState(() {
        _isSaving = false;
        _errorMessage = 'Koneksi bermasalah. Perubahan belum tersimpan.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final programsAsync = ref.watch(activeStudyProgramsProvider);
    final lockAcademicGrouping = widget.hasAttendanceRecords;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Identitas Responden')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (lockAcademicGrouping) ...[
              Card(
                color: Colors.amber.withValues(alpha: 0.14),
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.amber),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Program Studi, Konsentrasi, dan Angkatan dikunci karena responden sudah memiliki data absensi mata kuliah.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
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
              decoration: const InputDecoration(labelText: 'NIM'),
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
                final validValue = programs.any((p) => p.id == _studyProgramId)
                    ? _studyProgramId
                    : null;
                return DropdownButtonFormField<String>(
                  initialValue: validValue,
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
                  onChanged: lockAcademicGrouping
                      ? null
                      : (val) {
                          if (val != null) {
                            setState(() {
                              _studyProgramId = val;
                              _concentrationId = null;
                            });
                          }
                        },
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Gagal memuat prodi: $err'),
            ),
            const SizedBox(height: 14),
            ref
                .watch(activeConcentrationsByProgramProvider(_studyProgramId))
                .when(
                  data: (concentrations) {
                    final validValue =
                        concentrations.any((c) => c.id == _concentrationId)
                            ? _concentrationId
                            : null;
                    return DropdownButtonFormField<String>(
                      initialValue: validValue,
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
                      onChanged: lockAcademicGrouping
                          ? null
                          : (val) => setState(() => _concentrationId = val),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Gagal memuat konsentrasi: $err'),
                ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _cohortController,
              enabled: !lockAcademicGrouping,
              keyboardType: TextInputType.number,
              validator: AppValidators.cohortYear,
              decoration: const InputDecoration(
                labelText: 'Angkatan (Tahun)',
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: CheckboxListTile(
                value: _consentObtained,
                onChanged: (val) =>
                    setState(() => _consentObtained = val ?? false),
                title: const Text('Persetujuan Responden'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Perubahan'),
            ),
          ],
        ),
      ),
    );
  }
}
