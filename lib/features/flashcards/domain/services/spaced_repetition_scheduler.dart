import '../models/flashcard.dart';
import '../models/study_progress.dart';

/// SM-2-style scheduling for the app's two-button recall rating.
///
/// "Got it" maps to quality 4; "Still Learning" maps to quality 2. The
/// schedule is stored per user/card and due cards sort ahead of future reviews.
class SpacedRepetitionScheduler {
  const SpacedRepetitionScheduler._();

  static const double minimumEaseFactor = 1.3;

  static StudyProgress schedule({
    required String userId,
    required String deckId,
    required String cardId,
    required StudyResult result,
    required DateTime reviewedAt,
    StudyProgress? previous,
  }) {
    final int quality = result == StudyResult.gotIt ? 4 : 2;
    final double previousEase = previous?.easeFactor ?? 2.5;
    final double ease = (previousEase +
            (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02)))
        .clamp(minimumEaseFactor, 4.0)
        .toDouble();

    final int repetitions;
    final int intervalDays;
    if (quality < 3) {
      repetitions = 0;
      intervalDays = 1;
    } else {
      repetitions = (previous?.repetitionCount ?? 0) + 1;
      intervalDays = switch (repetitions) {
        1 => 1,
        2 => 6,
        _ => ((previous?.intervalDays ?? 6) * ease)
            .round()
            .clamp(1, 3650)
            .toInt(),
      };
    }

    final DateTime reviewedUtc = reviewedAt.toUtc();
    return StudyProgress(
      userId: userId,
      deckId: deckId,
      cardId: cardId,
      lastResult: result,
      lastReviewedAt: reviewedUtc,
      nextReviewAt: reviewedUtc.add(Duration(days: intervalDays)),
      repetitionCount: repetitions,
      easeFactor: ease,
      intervalDays: intervalDays,
    );
  }

  static bool isDue(StudyProgress? progress, DateTime now) =>
      progress == null ||
      progress.nextReviewAt == null ||
      !progress.nextReviewAt!.isAfter(now);

  /// Orders overdue and new cards first, oldest due first, then upcoming cards.
  static List<Flashcard> orderForStudy({
    required List<Flashcard> cards,
    required List<StudyProgress> progress,
    DateTime? now,
  }) {
    final DateTime current = (now ?? DateTime.now()).toUtc();
    final Map<String, StudyProgress> byCardId = <String, StudyProgress>{
      for (final StudyProgress item in progress) item.cardId: item,
    };
    final List<Flashcard> ordered = List<Flashcard>.of(cards);
    ordered.sort((Flashcard a, Flashcard b) {
      final DateTime dueA =
          byCardId[a.id]?.nextReviewAt?.toUtc() ?? current;
      final DateTime dueB =
          byCardId[b.id]?.nextReviewAt?.toUtc() ?? current;
      final bool aDue = !dueA.isAfter(current);
      final bool bDue = !dueB.isAfter(current);
      if (aDue != bDue) return aDue ? -1 : 1;
      final int byDueDate = dueA.compareTo(dueB);
      return byDueDate != 0 ? byDueDate : a.createdAt.compareTo(b.createdAt);
    });
    return List<Flashcard>.unmodifiable(ordered);
  }
}
