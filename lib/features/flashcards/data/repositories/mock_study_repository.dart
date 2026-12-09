import '../../domain/models/deck.dart';
import '../../domain/models/flashcard.dart';
import '../../domain/models/study_progress.dart';
import '../../domain/models/study_goal.dart';
import '../../domain/models/study_streak.dart';
import '../../domain/models/study_insights.dart';
import '../../domain/models/imported_flashcard.dart';
import '../../domain/repositories/study_repository.dart';
import '../mock/mock_study_store.dart';

class MockStudyRepository implements StudyRepository {
  final MockStudyStore _store;

  @override
  final String userId;

  MockStudyRepository({MockStudyStore? store, String userId = 'mock_user'})
    : _store = store ?? MockStudyStore(),
      userId = userId.trim() {
    if (this.userId.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }
  }

  Deck _requireOwnedDeck(String deckId) {
    for (final deck in _store.decks) {
      if (deck.id == deckId && deck.ownerId == userId) {
        return deck;
      }
    }
    throw StateError('Deck not found or access denied.');
  }

  @override
  Future<List<Deck>> fetchDecks() async {
    return List<Deck>.unmodifiable(
      _store.decks.where((deck) => deck.ownerId == userId),
    );
  }

  @override
  Future<void> createDeck({
    required String subjectId,
    required String title,
    String description = '',
  }) async {
    final cleanSubjectId = subjectId.trim();
    if (cleanSubjectId.isEmpty) {
      throw ArgumentError('Subject ID cannot be empty.');
    }
    _store.createDeck(
      title: title,
      description: description,
      ownerId: userId,
      subjectId: cleanSubjectId,
    );
  }

  @override
  Future<String> createDeckFromImport({
    required String subjectId,
    required String title,
    required List<ImportedFlashcard> cards,
  }) async {
    if (cards.isEmpty || cards.length > 450) {
      throw ArgumentError('Import between 1 and 450 flashcards at a time.');
    }
    final Deck deck = _store.createDeck(
      title: title,
      description: 'Imported from CSV',
      ownerId: userId,
      subjectId: subjectId,
    );
    for (final ImportedFlashcard card in cards) {
      _store.createFlashcard(
        deckId: deck.id,
        front: card.front,
        back: card.back,
      );
    }
    return deck.id;
  }

  @override
  Future<void> updateDeck({
    required String deckId,
    required String title,
    String description = '',
  }) async {
    _requireOwnedDeck(deckId);
    _store.updateDeck(deckId: deckId, title: title, description: description);
  }

  @override
  Future<void> archiveDeck({
    required String deckId,
    required bool archived,
  }) async {
    _requireOwnedDeck(deckId);
    _store.updateDeckLifecycle(deckId, isArchived: archived);
  }

  @override
  Future<DateTime> moveDeckToTrash(String deckId) async {
    _requireOwnedDeck(deckId);
    final DateTime purgeAt = DateTime.now().toUtc().add(
      const Duration(days: 30),
    );
    _store.updateDeckLifecycle(
      deckId,
      isArchived: false,
      deletedAt: DateTime.now().toUtc(),
      purgeAt: purgeAt,
    );
    return purgeAt;
  }

  @override
  Future<void> restoreDeck(String deckId) async {
    _requireOwnedDeck(deckId);
    _store.updateDeckLifecycle(
      deckId,
      isArchived: false,
      clearDeletedAt: true,
      clearPurgeAt: true,
    );
  }

  @override
  Future<void> purgeExpiredDeckTrash() async {
    final DateTime now = DateTime.now().toUtc();
    final List<String> expired = _store.decks
        .where(
          (Deck deck) =>
              deck.ownerId == userId &&
              deck.purgeAt != null &&
              !deck.purgeAt!.isAfter(now),
        )
        .map((Deck deck) => deck.id)
        .toList(growable: false);
    for (final String deckId in expired) {
      _requireOwnedDeck(deckId);
      _store.deleteDeck(deckId);
    }
  }

  @override
  Future<String> createDeckShare(String deckId) async {
    throw StateError('Deck sharing is available for signed-in Firebase decks.');
  }

  @override
  Future<String> importSharedDeck({
    required String code,
    required String subjectId,
  }) async {
    throw StateError('Deck sharing is available for signed-in Firebase decks.');
  }

  @override
  Future<void> deleteDeck(String deckId) async {
    _requireOwnedDeck(deckId);
    _store.deleteDeck(deckId);
  }

  @override
  Future<List<Flashcard>> fetchFlashcards({required String deckId}) async {
    _requireOwnedDeck(deckId);
    return _store.cardsForDeck(deckId);
  }

  @override
  Future<void> createFlashcard({
    required String deckId,
    required String front,
    required String back,
  }) async {
    _requireOwnedDeck(deckId);
    _store.createFlashcard(deckId: deckId, front: front, back: back);
  }

  @override
  Future<void> updateFlashcard({
    required String deckId,
    required String cardId,
    required String front,
    required String back,
  }) async {
    _requireOwnedDeck(deckId);
    _store.updateFlashcard(
      deckId: deckId,
      cardId: cardId,
      front: front,
      back: back,
    );
  }

  @override
  Future<void> deleteFlashcard({
    required String deckId,
    required String cardId,
  }) async {
    _requireOwnedDeck(deckId);
    _store.deleteFlashcard(deckId: deckId, cardId: cardId);
  }

  @override
  Future<List<StudyProgress>> fetchProgress({required String deckId}) async {
    _requireOwnedDeck(deckId);
    return _store.progressForDeck(userId: userId, deckId: deckId);
  }

  @override
  Future<StudyStreak> fetchStudyStreak() async => _store.studyStreak(userId);

  @override
  Future<StudyInsights> fetchStudyInsights() async {
    final Map<String, Map<String, int>> totals = <String, Map<String, int>>{};
    for (final Deck deck in await fetchDecks()) {
      final String subject = deck.subjectId ?? 'Other subjects';
      final Map<String, int> values = totals.putIfAbsent(
        subject,
        () => <String, int>{'cards': 0, 'reviewed': 0, 'mastered': 0},
      );
      final List<Flashcard> cards = await fetchFlashcards(deckId: deck.id);
      final List<StudyProgress> progress = await fetchProgress(deckId: deck.id);
      values['cards'] = values['cards']! + cards.length;
      values['reviewed'] = values['reviewed']! + progress.length;
      values['mastered'] = values['mastered']! +
          progress.where((StudyProgress item) =>
              item.lastResult == StudyResult.gotIt).length;
    }
    final List<StudyDayInsight> recentActivity = _store
        .studyActivities(userId)
        .map(
          (Map<String, Object?> row) => StudyDayInsight(
            dayKey: row['dayKey'] as String,
            cardsReviewed: row['cardsReviewed'] as int,
            focusMinutes: row['focusMinutes'] as int,
          ),
        )
        .toList(growable: false);
    return StudyInsights(
      recentActivity: recentActivity,
      subjects: totals.entries.map((MapEntry<String, Map<String, int>> entry) =>
          SubjectStudyInsight(
            subjectName: entry.key,
            totalCards: entry.value['cards']!,
            reviewedCards: entry.value['reviewed']!,
            masteredCards: entry.value['mastered']!,
          )).toList(),
    );
  }

  @override
  Future<StudyGoal> fetchStudyGoal() async => _store.studyGoal(userId);

  @override
  Future<void> saveStudyGoal(StudyGoal goal) async {
    if (goal.weeklyCardTarget < 0 ||
        goal.weeklyCardTarget > 5000 ||
        goal.weeklyFocusMinuteTarget < 0 ||
        goal.weeklyFocusMinuteTarget > 3000 ||
        !goal.hasAtLeastOneTarget) {
      throw ArgumentError('Set a valid weekly card or focus-time target.');
    }
    _store.setStudyGoal(userId, goal);
  }

  @override
  Future<void> recordFocusSession({required int focusMinutes}) async {
    if (focusMinutes < 1 || focusMinutes > 120) {
      throw ArgumentError('Focus minutes must be between 1 and 120.');
    }
    _store.recordStudyActivity(userId: userId, focusMinutes: focusMinutes);
  }

  @override
  Future<void> saveSessionResults({
    required String deckId,
    required Map<String, StudyResult> results,
    Map<String, Flashcard>? expectedCards,
    int focusMinutes = 0,
  }) async {
    _requireOwnedDeck(deckId);

    if (expectedCards != null) {
      if (expectedCards.length != results.length) {
        throw ArgumentError('Session snapshot mismatch.');
      }

      final currentCards = {
        for (final card in _store.cardsForDeck(deckId)) card.id: card,
      };

      for (final cardId in results.keys) {
        final expected = expectedCards[cardId];
        final current = currentCards[cardId];

        if (expected == null ||
            expected.id != cardId ||
            expected.deckId != deckId ||
            current == null ||
            current.front != expected.front ||
            current.back != expected.back) {
          throw StateError('Flashcard content changed during study.');
        }
      }
    }

    _store.saveSessionResults(
      userId: userId,
      deckId: deckId,
      results: results,
      focusMinutes: focusMinutes,
    );
  }

  @override
  Future<List<Flashcard>> fetchCardsNeedingReview({
    required String deckId,
  }) async {
    _requireOwnedDeck(deckId);
    return _store.cardsNeedingReview(userId: userId, deckId: deckId);
  }
}
