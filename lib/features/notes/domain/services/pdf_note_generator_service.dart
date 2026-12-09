import 'dart:typed_data';

class GeneratedNoteDraft {
  final String title;
  final String body;

  const GeneratedNoteDraft({required this.title, required this.body});
}

abstract interface class PdfNoteGeneratorService {
  Future<GeneratedNoteDraft> generateNote({
    required Uint8List pdfBytes,
    required String fileName,
  });
}
