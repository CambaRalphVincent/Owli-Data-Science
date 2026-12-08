import 'package:flutter/foundation.dart';

import '../../domain/services/ai_study_service.dart';
import 'firebase_ai_study_service.dart';

class FallbackAiStudyService implements AiStudyService {
  const FallbackAiStudyService({
    required AiStudyService remote,
    required AiStudyService local,
  }) : _remote = remote,
       _local = local;

  final AiStudyService _remote;
  final AiStudyService _local;

  Future<T> _withFallback<T>(Future<T> Function(AiStudyService service) call) async {
    try {
      return await call(_remote);
    } on AiStudyException {
      rethrow;
    } catch (error) {
      debugPrint(
        'Firebase AI Logic study request failed (${error.runtimeType}): $error; '
        'using local fallback.',
      );
      return call(_local);
    }
  }

  @override
  Future<AiStudySummary> summarize({
    required String noteTitle,
    required String noteBody,
  }) =>
      _withFallback(
        (AiStudyService service) => service.summarize(
          noteTitle: noteTitle,
          noteBody: noteBody,
        ),
      );

  @override
  Future<List<AiQuizQuestion>> generateQuiz({
    required String noteTitle,
    required String noteBody,
    int questionCount = 5,
  }) =>
      _withFallback(
        (AiStudyService service) => service.generateQuiz(
          noteTitle: noteTitle,
          noteBody: noteBody,
          questionCount: questionCount,
        ),
      );

  @override
  Future<AiReviewFeedback> evaluateAnswer({
    required String noteTitle,
    required String noteBody,
    required String question,
    required String expectedAnswer,
    required String userAnswer,
  }) =>
      _withFallback(
        (AiStudyService service) => service.evaluateAnswer(
          noteTitle: noteTitle,
          noteBody: noteBody,
          question: question,
          expectedAnswer: expectedAnswer,
          userAnswer: userAnswer,
        ),
      );
}
