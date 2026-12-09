import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/validators/app_validators.dart';
import '../../../models/respondent.dart';
import '../../../repositories/assessment_repository.dart';
import '../../attendance/screens/attendance_screen.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../self_assessment/controllers/self_assessment_controller.dart';

class GpaInputScreen extends ConsumerStatefulWidget {
  const GpaInputScreen({
    super.key,
    required this.respondent,
    required this.submissionId,
  });

  final Respondent respondent;
  final String submissionId;

  @override
  ConsumerState<GpaInputScreen> createState() => _GpaInputScreenState();
}

class _GpaInputScreenState extends ConsumerState<GpaInputScreen> {
  final _formKey = GlobalKey<FormState>();
  final _gpaController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _gpaController.dispose();
    super.dispose();
  }

  Future<void> _submitAndLock() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Submit & Kunci'),
        content: const Text(
          'Setelah disimpan, jawaban Self Assessment dan nilai IPK akan DIKUNCI secara permanen dan tidak dapat diedit melalui aplikasi. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Periksa Lagi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Submit & Kunci'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final parsedGpa = double.parse(
        _gpaController.text.trim().replaceAll(',', '.'),
      );
      await ref.read(assessmentRepositoryProvider).submitAndLockAssessment(
            submissionId: widget.submissionId,
            gpa: parsedGpa,
          );

      ref.invalidate(dashboardSummariesProvider);
      ref.invalidate(selfAssessmentSessionProvider(widget.respondent.id));

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Data Terkunci'),
          content: Text(
            'Self Assessment dan IPK (${parsedGpa.toStringAsFixed(2)}) untuk ${widget.respondent.fullName} berhasil disimpan dan dikunci.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text('Nanti / Selesai'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        AttendanceScreen(respondent: widget.respondent),
                  ),
                );
              },
              child: const Text('Lanjut Isi Absensi'),
            ),
          ],
        ),
      );
    } on PostgrestException catch (e) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Gagal terhubung ke server. Data belum dikunci.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Input Nilai IPK')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(widget.respondent.fullName),
                subtitle: Text('NIM: ${widget.respondent.nim}'),
              ),
            ),
            const SizedBox(height: 16),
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
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _gpaController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: AppValidators.gpa,
              decoration: const InputDecoration(
                labelText: 'Nilai IPK (0.00 – 4.00)',
                hintText: 'Contoh: 3.65',
                prefixIcon: Icon(Icons.grade_outlined),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              color: Colors.amber.withValues(alpha: 0.14),
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, color: Colors.amber),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Self Assessment dan IPK akan langsung dikunci setelah Anda menekan Submit & Kunci.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSubmitting ? null : _submitAndLock,
              icon: _isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.lock_outline),
              label: Text(_isSubmitting ? 'Mengunci Data...' : 'Submit & Kunci'),
            ),
          ],
        ),
      ),
    );
  }
}
