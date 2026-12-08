import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cosmic_background.dart';
import '../../data/services/csv_flashcard_parser.dart';
import '../../domain/models/imported_flashcard.dart';
import '../../domain/repositories/study_repository.dart';

class CsvFlashcardImportScreen extends StatefulWidget {
  const CsvFlashcardImportScreen({
    super.key,
    required this.repository,
    required this.subjectId,
    required this.csvText,
    required this.fileName,
  });

  final StudyRepository repository;
  final String subjectId;
  final String csvText;
  final String fileName;

  @override
  State<CsvFlashcardImportScreen> createState() =>
      _CsvFlashcardImportScreenState();
}

class _CsvFlashcardImportScreenState extends State<CsvFlashcardImportScreen> {
  final TextEditingController _titleController = TextEditingController();
  String _delimiter = ',';
  bool _hasHeader = true;
  int _frontColumn = 0;
  int _backColumn = 1;
  List<List<String>> _rows = <List<String>>[];
  String? _parseError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.fileName.replaceFirst(
      RegExp(r'\.csv$', caseSensitive: false),
      '',
    );
    _parseRows();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _parseRows() {
    try {
      _rows = CsvFlashcardParser.parse(
        widget.csvText,
        delimiter: _delimiter,
      );
      _parseError = null;
    } on FormatException catch (error) {
      _rows = <List<String>>[];
      _parseError = error.message;
    }
    final int columns = _columnCount;
    if (columns < 2) {
      _parseError ??= 'The CSV needs at least two columns.';
    }
    if (_frontColumn >= columns) _frontColumn = 0;
    if (_backColumn >= columns) _backColumn = columns > 1 ? 1 : 0;
  }

  int get _columnCount => _rows.fold<int>(
        0,
        (int count, List<String> row) =>
            count > row.length ? count : row.length,
      );

  List<String> get _columnLabels {
    final List<String> labels = <String>[];
    for (int index = 0; index < _columnCount; index++) {
      final String header = _hasHeader && _rows.isNotEmpty && index < _rows.first.length
          ? _rows.first[index].trim()
          : '';
      labels.add(header.isEmpty ? 'Column ' + (index + 1).toString() : header);
    }
    return labels;
  }

  List<ImportedFlashcard> get _cards {
    final Iterable<List<String>> dataRows =
        _rows.skip(_hasHeader && _rows.isNotEmpty ? 1 : 0);
    return dataRows
        .where((List<String> row) =>
            _frontColumn < row.length && _backColumn < row.length)
        .map((List<String> row) => ImportedFlashcard(
              front: row[_frontColumn].trim(),
              back: row[_backColumn].trim(),
            ))
        .where((ImportedFlashcard card) =>
            card.front.isNotEmpty && card.back.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> _save() async {
    final List<ImportedFlashcard> cards = _cards;
    final String title = _titleController.text.trim();
    if (title.isEmpty || cards.isEmpty || _frontColumn == _backColumn) return;
    if (cards.length > 450) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Import up to 450 flashcards at a time.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final String deckId = await widget.repository.createDeckFromImport(
        subjectId: widget.subjectId,
        title: title,
        cards: cards,
      );
      if (mounted) Navigator.of(context).pop<String>(deckId);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the imported deck. Check your connection and try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> columns = _columnLabels;
    final List<ImportedFlashcard> preview = _cards.take(3).toList();
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Import CSV cards'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: <Widget>[
              Card(
                color: AppColors.cardSurface,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      TextField(
                        controller: _titleController,
                        decoration: const InputDecoration(labelText: 'New deck title'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: _delimiter,
                        decoration: const InputDecoration(labelText: 'Delimiter'),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem(value: ',', child: Text('Comma (,)')),
                          DropdownMenuItem(value: ';', child: Text('Semicolon (;)')),
                          DropdownMenuItem(value: '\t', child: Text('Tab')),
                        ],
                        onChanged: _saving ? null : (String? value) {
                          if (value == null) return;
                          setState(() {
                            _delimiter = value;
                            _parseRows();
                          });
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('First row contains column names'),
                        value: _hasHeader,
                        onChanged: _saving ? null : (bool value) =>
                            setState(() => _hasHeader = value),
                      ),
                      if (columns.length >= 2) ...<Widget>[
                        DropdownButtonFormField<int>(
                          value: _frontColumn,
                          decoration: const InputDecoration(labelText: 'Question column'),
                          items: <DropdownMenuItem<int>>[
                            for (int i = 0; i < columns.length; i++)
                              DropdownMenuItem(value: i, child: Text(columns[i])),
                          ],
                          onChanged: _saving ? null : (int? value) {
                            if (value != null) setState(() => _frontColumn = value);
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
                          value: _backColumn,
                          decoration: const InputDecoration(labelText: 'Answer column'),
                          items: <DropdownMenuItem<int>>[
                            for (int i = 0; i < columns.length; i++)
                              DropdownMenuItem(value: i, child: Text(columns[i])),
                          ],
                          onChanged: _saving ? null : (int? value) {
                            if (value != null) setState(() => _backColumn = value);
                          },
                        ),
                      ],
                      if (_parseError != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(_parseError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                color: AppColors.cardSurface,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Preview · ' + _cards.length.toString() + ' cards',
                          style: const TextStyle(color: AppColors.deepPlum, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      if (preview.isEmpty)
                        const Text('No complete question and answer rows found.',
                            style: TextStyle(color: AppColors.mutedPlum))
                      else
                        for (final ImportedFlashcard card in preview)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              card.front + '  →  ' + card.back,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppColors.deepPlum),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _saving ||
                        _parseError != null ||
                        _frontColumn == _backColumn ||
                        _cards.isEmpty
                    ? null
                    : _save,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.file_download_done_outlined),
                label: Text(_saving ? 'Importing…' : 'Create deck and import cards'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
