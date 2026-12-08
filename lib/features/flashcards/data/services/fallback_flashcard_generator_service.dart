import 'package:flutter/foundation.dart';

import '../../domain/services/flashcard_generator_service.dart';

/// Uses Firebase AI Logic first and falls back to the local generator for
/// connectivity, provider, quota, or response-format failures.
class FallbackFlashcardGeneratorService implements FlashcardGeneratorService {
  const FallbackFlashcardGeneratorService({
    required FlashcardGeneratorService remote,
    required FlashcardGeneratorService local,
  }) : _remote = remote,
       _local = local;

  final FlashcardGeneratorService _remote;
  final FlashcardGeneratorService _local;

  @override
  Future<List<GeneratedFlashcardDraft>> generateFromNote({
    required String noteTitle,
    required String noteBody,
    String? noteId,
    int maxCards = 6,
  }) async {
    try {
      return await _remote.generateFromNote(
        noteTitle: noteTitle,
        noteBody: noteBody,
        noteId: noteId,
        maxCards: maxCards,
      );
    } on FlashcardGenerationException {
      rethrow;
    } catch (error) {
      debugPrint(
        'Firebase AI Logic failed (${error.runtimeType}); using local fallback.',
      );
    }

    return _local.generateFromNote(
      noteTitle: noteTitle,
      noteBody: noteBody,
      noteId: noteId,
      maxCards: maxCards,
    );
  }
}
