class CsvFlashcardParser {
  const CsvFlashcardParser._();

  static List<List<String>> parse(String input, {String delimiter = ','}) {
    if (delimiter.length != 1) {
      throw ArgumentError('CSV delimiter must be one character.');
    }
    final String text = input.startsWith('\uFEFF') ? input.substring(1) : input;
    final List<List<String>> rows = <List<String>>[];
    final List<String> row = <String>[];
    final StringBuffer field = StringBuffer();
    bool quoted = false;

    for (int index = 0; index < text.length; index++) {
      final String char = text[index];
      if (quoted) {
        if (char == '"') {
          if (index + 1 < text.length && text[index + 1] == '"') {
            field.write('"');
            index++;
          } else {
            quoted = false;
          }
        } else {
          field.write(char);
        }
        continue;
      }

      if (char == '"' && field.isEmpty) {
        quoted = true;
      } else if (char == delimiter) {
        row.add(field.toString());
        field.clear();
      } else if (char == '\n' || char == '\r') {
        row.add(field.toString());
        field.clear();
        if (row.any((String value) => value.trim().isNotEmpty)) {
          rows.add(List<String>.unmodifiable(row));
        }
        row.clear();
        if (char == '\r' && index + 1 < text.length && text[index + 1] == '\n') {
          index++;
        }
      } else {
        field.write(char);
      }
    }

    if (quoted) {
      throw const FormatException('The CSV contains an unclosed quoted field.');
    }
    row.add(field.toString());
    if (row.any((String value) => value.trim().isNotEmpty)) {
      rows.add(List<String>.unmodifiable(row));
    }
    return List<List<String>>.unmodifiable(rows);
  }
}
