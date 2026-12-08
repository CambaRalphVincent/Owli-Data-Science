import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

class DocxTextExtractor {
  const DocxTextExtractor._();

  static const int maxInputBytes = 5 * 1024 * 1024;
  static const int maxExpandedBytes = 20 * 1024 * 1024;
  static const int maxDocumentXmlBytes = 8 * 1024 * 1024;
  static const int _endRecordSignature = 0x06054b50;
  static const int _centralFileSignature = 0x02014b50;

  static String extract(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxInputBytes) {
      throw const FormatException('Choose a DOCX file smaller than 5 MB.');
    }
    _validateArchiveLimits(bytes);

    final Archive archive = ZipDecoder().decodeBytes(bytes, verify: true);
    ArchiveFile? documentFile;
    for (final ArchiveFile file in archive.files) {
      if (file.isFile && file.name == 'word/document.xml') {
        documentFile = file;
        break;
      }
    }
    if (documentFile == null) {
      throw const FormatException('This DOCX has no Word document content.');
    }
    final Object? rawContent = documentFile.content;
    if (rawContent is! List<int> ||
        rawContent.length > maxDocumentXmlBytes) {
      throw const FormatException('The DOCX document content is too large.');
    }

    final String xmlText = utf8.decode(rawContent);
    final XmlDocument document = XmlDocument.parse(xmlText);
    final List<String> paragraphs = <String>[];
    for (final XmlElement paragraph in document.findAllElements('w:p')) {
      final String text = paragraph
          .findAllElements('w:t')
          .map((XmlElement node) => node.innerText)
          .join();
      if (text.trim().isNotEmpty) {
        paragraphs.add(text);
      }
    }

    final String result = paragraphs.join('\n').trim();
    if (result.isEmpty) {
      throw const FormatException('No readable text was found in this DOCX.');
    }
    if (result.length > 100000) {
      throw const FormatException('This DOCX contains too much text to import.');
    }
    return result;
  }

  static void _validateArchiveLimits(Uint8List bytes) {
    if (bytes.length < 22) {
      throw const FormatException('This is not a valid DOCX archive.');
    }
    final ByteData data = ByteData.sublistView(bytes);
    final int minimumOffset = bytes.length > 65557 ? bytes.length - 65557 : 0;
    int endOffset = -1;
    for (int offset = bytes.length - 22; offset >= minimumOffset; offset--) {
      if (data.getUint32(offset, Endian.little) != _endRecordSignature) {
        continue;
      }
      final int commentLength = data.getUint16(offset + 20, Endian.little);
      if (offset + 22 + commentLength == bytes.length) {
        endOffset = offset;
        break;
      }
    }
    if (endOffset < 0) {
      throw const FormatException('This is not a valid DOCX archive.');
    }

    final int diskNumber = data.getUint16(endOffset + 4, Endian.little);
    final int centralDisk = data.getUint16(endOffset + 6, Endian.little);
    final int entriesOnDisk = data.getUint16(endOffset + 8, Endian.little);
    final int entryCount = data.getUint16(endOffset + 10, Endian.little);
    final int centralSize = data.getUint32(endOffset + 12, Endian.little);
    final int centralOffset = data.getUint32(endOffset + 16, Endian.little);
    if (diskNumber != 0 ||
        centralDisk != 0 ||
        entriesOnDisk != entryCount ||
        entryCount == 0 ||
        entryCount > 2048 ||
        centralSize == 0xffffffff ||
        centralOffset == 0xffffffff ||
        centralOffset + centralSize > endOffset) {
      throw const FormatException('This DOCX archive is unsupported or invalid.');
    }

    int offset = centralOffset;
    int expandedTotal = 0;
    bool hasDocumentXml = false;
    for (int index = 0; index < entryCount; index++) {
      if (offset + 46 > centralOffset + centralSize ||
          data.getUint32(offset, Endian.little) != _centralFileSignature) {
        throw const FormatException('This DOCX archive is damaged.');
      }
      final int flags = data.getUint16(offset + 8, Endian.little);
      final int expandedSize = data.getUint32(offset + 24, Endian.little);
      final int nameLength = data.getUint16(offset + 28, Endian.little);
      final int extraLength = data.getUint16(offset + 30, Endian.little);
      final int commentLength = data.getUint16(offset + 32, Endian.little);
      if ((flags & 1) != 0 || expandedSize == 0xffffffff) {
        throw const FormatException('Encrypted or oversized DOCX files are unsupported.');
      }
      final int nameStart = offset + 46;
      final int nextOffset = nameStart + nameLength + extraLength + commentLength;
      if (nextOffset > centralOffset + centralSize) {
        throw const FormatException('This DOCX archive is damaged.');
      }
      final String name = utf8.decode(bytes.sublist(nameStart, nameStart + nameLength));
      if (name == 'word/document.xml') {
        hasDocumentXml = true;
        if (expandedSize > maxDocumentXmlBytes) {
          throw const FormatException('The DOCX document content is too large.');
        }
      }
      expandedTotal += expandedSize;
      if (expandedTotal > maxExpandedBytes) {
        throw const FormatException('This DOCX expands beyond the import size limit.');
      }
      offset = nextOffset;
    }
    if (offset != centralOffset + centralSize || !hasDocumentXml) {
      throw const FormatException('This DOCX has no valid Word document content.');
    }
  }
}
