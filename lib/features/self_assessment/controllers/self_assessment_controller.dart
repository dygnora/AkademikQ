import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/answer_option.dart';
import '../../../models/assessment_submission.dart';
import '../../../models/instrument.dart';
import '../../../models/question.dart';
import '../../../repositories/assessment_repository.dart';

class SelfAssessmentSession {
  const SelfAssessmentSession({
    required this.instrument,
    required this.questions,
    required this.answerOptions,
    required this.submission,
    required this.selectedOptionByQuestion,
  });

  final Instrument instrument;
  final List<Question> questions;
  final List<AnswerOption> answerOptions;
  final AssessmentSubmission submission;

  /// Map of `questionId -> answerOptionId`.
  final Map<String, String> selectedOptionByQuestion;

  bool get isComplete =>
      questions.isNotEmpty &&
      questions.every((q) => selectedOptionByQuestion.containsKey(q.id));
}

final selfAssessmentSessionProvider =
    FutureProvider.family<SelfAssessmentSession?, String>((
      ref,
      respondentId,
    ) async {
      final repo = ref.watch(assessmentRepositoryProvider);

      // Check existing submission first so locked respondents always load
      // the exact instrument version they were assessed with.
      final existingSub = await repo.fetchSubmissionByRespondent(respondentId);
      Instrument? instrument;
      if (existingSub != null) {
        final all = await repo.fetchAllInstruments();
        instrument = all.where((i) => i.id == existingSub.instrumentId).firstOrNull;
      } else {
        instrument = await repo.fetchActiveInstrument();
      }

      if (instrument == null) return null;

      final questions = await repo.fetchQuestions(instrument.id);
      final options = await repo.fetchAnswerOptions(instrument.id);
      if (questions.isEmpty || options.isEmpty) return null;

      final submission = existingSub ??
          await repo.getOrCreateDraftSubmission(
            respondentId: respondentId,
            instrumentId: instrument.id,
          );

      final answers = await repo.fetchAnswers(submission.id);
      final selectedMap = <String, String>{
        for (final ans in answers) ans.questionId: ans.answerOptionId,
      };

      return SelfAssessmentSession(
        instrument: instrument,
        questions: questions,
        answerOptions: options,
        submission: submission,
        selectedOptionByQuestion: selectedMap,
      );
    });
