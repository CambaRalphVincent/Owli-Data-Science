/// Editable flashcard draft produced by Owli AI from a saved study note.
class GeneratedFlashcardDraft {
  const GeneratedFlashcardDraft({
    required this.front,
    required this.back,
  });

  final String front;
  final String back;

  GeneratedFlashcardDraft copyWith({
    String? front,
    String? back,
  }) {
    return GeneratedFlashcardDraft(
      front: front ?? this.front,
      back: back ?? this.back,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GeneratedFlashcardDraft &&
        other.front == front &&
        other.back == back;
  }

  @override
  int get hashCode => Object.hash(front, back);
}

/// A generation request rejected before contacting the AI provider.
class FlashcardGenerationException implements Exception {
  const FlashcardGenerationException({
    required this.code,
    required this.message,
  });

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Generates study flashcard Q&A drafts from a note's title and body.
abstract class FlashcardGeneratorService {
  Future<List<GeneratedFlashcardDraft>> generateFromNote({
    required String noteTitle,
    required String noteBody,
    String? noteId,
    int maxCards = 6,
  });
}
