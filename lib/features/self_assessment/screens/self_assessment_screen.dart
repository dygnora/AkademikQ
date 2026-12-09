import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/answer_option.dart';
import '../../../models/respondent.dart';
import '../../../repositories/assessment_repository.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../gpa/screens/gpa_input_screen.dart';
import '../controllers/self_assessment_controller.dart';

class SelfAssessmentScreen extends ConsumerStatefulWidget {
  const SelfAssessmentScreen({
    super.key,
    required this.respondent,
  });

  final Respondent respondent;

  @override
  ConsumerState<SelfAssessmentScreen> createState() =>
      _SelfAssessmentScreenState();
}

class _SelfAssessmentScreenState extends ConsumerState<SelfAssessmentScreen> {
  int _currentIndex = 0;
  bool _isReviewMode = false;
  bool _isSavingAnswer = false;
  final Map<String, String> _localSelections = {};
  bool _hydratedLocal = false;

  Future<void> _selectAnswer({
    required SelfAssessmentSession session,
    required String questionId,
    required String optionId,
  }) async {
    if (session.submission.isLocked || _isSavingAnswer) return;

    setState(() {
      _localSelections[questionId] = optionId;
      _isSavingAnswer = true;
    });

    try {
      await ref.read(assessmentRepositoryProvider).upsertAnswer(
            submissionId: session.submission.id,
            questionId: questionId,
            instrumentId: session.instrument.id,
            answerOptionId: optionId,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan jawaban: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingAnswer = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync =
        ref.watch(selfAssessmentSessionProvider(widget.respondent.id));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Self Assessment'),
            Text(
              widget.respondent.fullName,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.normal,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
      body: sessionAsync.when(
        data: (session) {
          if (session == null) {
            return const _NoActiveInstrumentView();
          }

          if (!_hydratedLocal) {
            _localSelections.addAll(session.selectedOptionByQuestion);
            _hydratedLocal = true;
          }

          if (session.submission.isLocked) {
            return _LockedAssessmentView(
              session: session,
              selections: _localSelections,
            );
          }

          if (_isReviewMode) {
            return _ReviewAnswersView(
              session: session,
              selections: _localSelections,
              onEditQuestion: (index) {
                setState(() {
                  _currentIndex = index;
                  _isReviewMode = false;
                });
              },
              onProceedToGpa: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => GpaInputScreen(
                      respondent: widget.respondent,
                      submissionId: session.submission.id,
                    ),
                  ),
                );
              },
            );
          }

          final question = session.questions[_currentIndex];
          final total = session.questions.length;
          final selectedOptionId = _localSelections[question.id];
          final allAnswered = session.questions
              .every((q) => _localSelections.containsKey(q.id));

          return Column(
            children: [
              LinearProgressIndicator(
                value: (_currentIndex + 1) / total,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: ListView(
                    key: ValueKey(question.id),
                    padding: const EdgeInsets.all(20),
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pertanyaan ${_currentIndex + 1} dari $total',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          if (question.dimension != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .secondaryContainer
                                    .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                question.dimension!,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSecondaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            question.questionText,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(height: 1.45),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      ...session.answerOptions.map((option) {
                        final isSelected = selectedOptionId == option.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Semantics(
                            button: true,
                            selected: isSelected,
                            label: option.optionLabel,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _selectAnswer(
                                session: session,
                                questionId: question.id,
                                optionId: option.id,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Theme.of(context)
                                          .colorScheme
                                          .primaryContainer
                                      : Theme.of(context).cardTheme.color ??
                                          Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.grey.shade300,
                                    width: isSelected ? 1.8 : 1,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSelected
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      color: isSelected
                                          ? Theme.of(context)
                                              .colorScheme
                                              .primary
                                          : Colors.grey,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        option.optionLabel,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge
                                            ?.copyWith(
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.normal,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _currentIndex > 0
                            ? () => setState(() => _currentIndex--)
                            : null,
                        child: const Text('Kembali'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: selectedOptionId == null || _isSavingAnswer
                            ? null
                            : () {
                                if (_currentIndex < total - 1) {
                                  setState(() => _currentIndex++);
                                } else if (allAnswered) {
                                  setState(() => _isReviewMode = true);
                                }
                              },
                        child: Text(
                          _currentIndex < total - 1
                              ? 'Selanjutnya'
                              : 'Review Jawaban',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal memuat instrumen: $err'),
          ),
        ),
      ),
    );
  }
}

Color _colorForAnswerOption(
  AnswerOption? option, {
  required bool isReverseScored,
}) {
  if (option == null) return Colors.grey;
  final level = isReverseScored ? (5 - option.optionOrder) : option.optionOrder;
  return switch (level) {
    1 => Colors.red.shade700,
    2 => Colors.orange.shade800,
    3 => Colors.blue.shade700,
    4 => Colors.green.shade700,
    _ => Colors.grey,
  };
}

class _ReviewAnswersView extends StatelessWidget {
  const _ReviewAnswersView({
    required this.session,
    required this.selections,
    required this.onEditQuestion,
    required this.onProceedToGpa,
  });

  final SelfAssessmentSession session;
  final Map<String, String> selections;
  final void Function(int index) onEditQuestion;
  final VoidCallback onProceedToGpa;

  @override
  Widget build(BuildContext context) {
    final optionLookup = {
      for (final o in session.answerOptions) o.id: o,
    };

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).colorScheme.primaryContainer,
          child: const Text(
            'Review Jawaban Self Assessment. Ketuk pertanyaan jika ingin mengubah jawaban sebelum lanjut ke input IPK.',
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: session.questions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final q = session.questions[index];
              final option = optionLookup[selections[q.id]];
              final color = _colorForAnswerOption(
                option,
                isReverseScored: q.isReverseScored,
              );
              return Card(
                child: ListTile(
                  title: Text('${index + 1}. ${q.questionText}'),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: StatusBadge(
                        label: option?.optionLabel ?? '-',
                        color: color,
                      ),
                    ),
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => onEditQuestion(index),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: onProceedToGpa,
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Lanjut ke Input IPK'),
          ),
        ),
      ],
    );
  }
}

class _LockedAssessmentView extends StatelessWidget {
  const _LockedAssessmentView({
    required this.session,
    required this.selections,
  });

  final SelfAssessmentSession session;
  final Map<String, String> selections;

  @override
  Widget build(BuildContext context) {
    final optionLookup = {
      for (final o in session.answerOptions) o.id: o,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.amber.withValues(alpha: 0.14),
          child: const ListTile(
            leading: Icon(Icons.lock_outline, color: Colors.amber),
            title: Text('Self Assessment & IPK Terkunci'),
            subtitle: Text(
              'Data sudah disubmit dan dikunci pada level database. Tidak dapat diubah melalui aplikasi.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...session.questions.asMap().entries.map((entry) {
          final q = entry.value;
          final option = optionLookup[selections[q.id]];
          final color = _colorForAnswerOption(
            option,
            isReverseScored: q.isReverseScored,
          );
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${entry.key + 1}. ${q.questionText}',
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  StatusBadge(
                    label: option?.optionLabel ?? '-',
                    color: color,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _NoActiveInstrumentView extends StatelessWidget {
  const _NoActiveInstrumentView();

  @override
  Widget build(BuildContext context) {
    return const EmptyStateView(
      icon: Icons.quiz_outlined,
      title: 'Instrumen Self Assessment Belum Siap',
      subtitle:
          'Belum ada instrumen aktif yang memiliki pertanyaan dan 4 pilihan jawaban Likert. '
          'Admin dapat menambah dan mengaktifkan instrumen melalui menu Pengelolaan Master Data.',
    );
  }
}
