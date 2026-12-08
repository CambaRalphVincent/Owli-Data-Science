import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Extracts Latin-script text from a local image using on-device ML Kit.
class ImageOcrService {
  const ImageOcrService();

  static const int maxImageBytes = 12 * 1024 * 1024;

  Future<String> extractText(String imagePath) async {
    final TextRecognizer recognizer = TextRecognizer(
      script: TextRecognitionScript.latin,
    );
    try {
      final RecognizedText result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return result.text.trim();
    } finally {
      await recognizer.close();
    }
  }
}
