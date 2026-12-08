import '../models/deck.dart';
import '../models/flashcard.dart';
import '../models/study_progress.dart';
import '../models/study_goal.dart';
import '../models/study_streak.dart';
import '../models/study_insights.dart';
import '../models/imported_flashcard.dart';

abstract interface class StudyRepository {
  String get userId;

  Future<List<Deck>> fetchDecks();

  Future<void> createDeck({
    required String subjectId,
    required String title,
    String description = '',
  });

  Future<String> createDeckFromImport({
    required String subjectId,
    required String title,
    required List<ImportedFlashcard> cards,
  });

  Future<void> updateDeck({
    required String deckId,
    required String title,
    String description = '',
  });

  Future<void> archiveDeck({
    required String deckId,
    required bool archived,
  });

  Future<DateTime> moveDeckToTrash(String deckId);

  Future<void> restoreDeck(String deckId);

  Future<void> purgeExpiredDeckTrash();

  Future<String> createDeckShare(String deckId);

  Future<String> importSharedDeck({
    required String code,
    required String subjectId,
  });

  Future<void> deleteDeck(String deckId);

  Future<List<Flashcard>> fetchFlashcards({required String deckId});

  Future<void> createFlashcard({
    required String deckId,
    required String front,
    required String back,
  });

  Future<void> updateFlashcard({
    required String deckId,
    required String cardId,
    required String front,
    required String back,
  });

  Future<void> deleteFlashcard({
    required String deckId,
    required String cardId,
  });

  Future<List<StudyProgress>> fetchProgress({required String deckId});

  Future<StudyStreak> fetchStudyStreak();

  Future<StudyInsights> fetchStudyInsights();

  Future<StudyGoal> fetchStudyGoal();

  Future<void> saveStudyGoal(StudyGoal goal);

  Future<void> recordFocusSession({required int focusMinutes});

  Future<void> saveSessionResults({
    required String deckId,
    required Map<String, StudyResult> results,
    Map<String, Flashcard>? expectedCards,
    int focusMinutes = 0,
  });

  Future<List<Flashcard>> fetchCardsNeedingReview({required String deckId});
}
