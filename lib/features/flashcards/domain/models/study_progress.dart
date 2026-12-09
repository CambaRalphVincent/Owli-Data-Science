enum StudyResult { gotIt, stillLearning }

class StudyProgress {
  final String userId;
  final String cardId;
  final String deckId;
  final StudyResult lastResult;
  final DateTime lastReviewedAt;
  final DateTime? nextReviewAt;
  final int repetitionCount;
  final double easeFactor;
  final int intervalDays;

  const StudyProgress({
    required this.userId,
    required this.cardId,
    required this.deckId,
    required this.lastResult,
    required this.lastReviewedAt,
    this.nextReviewAt,
    this.repetitionCount = 0,
    this.easeFactor = 2.5,
    this.intervalDays = 0,
  });
}
