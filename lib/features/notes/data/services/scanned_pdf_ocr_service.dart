import 'dart:io';

import 'package:flutter/services.dart';

import 'image_ocr_service.dart';

/// Renders PDF pages locally on Android, then recognizes text on-device.
class ScannedPdfOcrService {
  const ScannedPdfOcrService({ImageOcrService imageOcr = const ImageOcrService()})
    : _imageOcr = imageOcr;

  static const MethodChannel _channel = MethodChannel('owli/pdf_ocr');
  final ImageOcrService _imageOcr;

  Future<String> extractText(String pdfPath) async {
    final List<dynamic>? renderedPaths = await _channel.invokeListMethod<dynamic>(
      'renderPdfPages',
      <String, Object?>{'path': pdfPath},
    );
    final List<String> paths = (renderedPaths ?? const <dynamic>[])
        .whereType<String>()
        .toList(growable: false);
    if (paths.isEmpty) {
      throw StateError('This PDF did not contain any readable pages.');
    }

    try {
      final List<String> pageText = <String>[];
      for (int index = 0; index < paths.length; index++) {
        final String text = await _imageOcr.extractText(paths[index]);
        if (text.isNotEmpty) {
          pageText.add('## Page ${index + 1}\n\n$text');
        }
      }
      if (pageText.isEmpty) {
        throw StateError(
          'No readable text was found. Try a clearer scan or a text-based PDF.',
        );
      }
      return pageText.join('\n\n');
    } finally {
      for (final String path in paths) {
        try {
          await File(path).delete();
        } on FileSystemException {
          // The OS may already have cleared this temporary cache file.
        }
      }
    }
  }
}
