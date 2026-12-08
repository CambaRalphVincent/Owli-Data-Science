class AiStudyException implements Exception {
  const AiStudyException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Summary produced from a saved note. The fallback flag lets the UI tell the
/// learner when it used the offline text extractor.
class AiStudySummary {
  const AiStudySummary({
    required this.text,
    this.usedLocalFallback = false,
  });

  final String text;
  final bool usedLocalFallback;

  AiStudySummary copyWith({String? text, bool? usedLocalFallback}) {
    return AiStudySummary(
      text: text ?? this.text,
      usedLocalFallback: usedLocalFallback ?? this.usedLocalFallback,
    );
  }
}

/// A multiple-choice question generated from a note.
class AiQuizQuestion {
  const AiQuizQuestion({
    required this.question,
    required this.options,
    required this.correctAnswerIndex,
    required this.explanation,
    required this.topic,
    this.usedLocalFallback = false,
  });

  final String question;
  final List<String> options;
  final int correctAnswerIndex;
  final String explanation;
  final String topic;
  final bool usedLocalFallback;

  String get correctAnswer => options[correctAnswerIndex];

  AiQuizQuestion copyWith({bool? usedLocalFallback}) {
    return AiQuizQuestion(
      question: question,
      options: options,
      correctAnswerIndex: correctAnswerIndex,
      explanation: explanation,
      topic: topic,
      usedLocalFallback: usedLocalFallback ?? this.usedLocalFallback,
    );
  }
}

/// Feedback for one free-response answer in reviewer mode.
class AiReviewFeedback {
  const AiReviewFeedback({
    required this.isCorrect,
    required this.feedback,
    required this.weakArea,
    this.usedLocalFallback = false,
  });

  final bool isCorrect;
  final String feedback;
  final String weakArea;
  final bool usedLocalFallback;

  AiReviewFeedback copyWith({bool? usedLocalFallback}) {
    return AiReviewFeedback(
      isCorrect: isCorrect,
      feedback: feedback,
      weakArea: weakArea,
      usedLocalFallback: usedLocalFallback ?? this.usedLocalFallback,
    );
  }
}

/// Generates AI-supported study materials from saved notes.
abstract class AiStudyService {
  Future<AiStudySummary> summarize({
    required String noteTitle,
    required String noteBody,
  });

  Future<List<AiQuizQuestion>> generateQuiz({
    required String noteTitle,
    required String noteBody,
    int questionCount = 5,
  });

  Future<AiReviewFeedback> evaluateAnswer({
    required String noteTitle,
    required String noteBody,
    required String question,
    required String expectedAnswer,
    required String userAnswer,
  });
}
