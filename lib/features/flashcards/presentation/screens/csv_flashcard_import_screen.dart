import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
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
      _rows = CsvFlashcardParser.parse(widget.csvText, delimiter: _delimiter);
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
    (int count, List<String> row) => count > row.length ? count : row.length,
  );

  List<String> get _columnLabels {
    final List<String> labels = <String>[];
    for (int index = 0; index < _columnCount; index++) {
      final String header =
          _hasHeader && _rows.isNotEmpty && index < _rows.first.length
          ? _rows.first[index].trim()
          : '';
      labels.add(header.isEmpty ? 'Column ${index + 1}' : header);
    }
    return labels;
  }

  List<ImportedFlashcard> get _cards {
    final Iterable<List<String>> dataRows = _rows.skip(
      _hasHeader && _rows.isNotEmpty ? 1 : 0,
    );
    return dataRows
        .where(
          (List<String> row) =>
              _frontColumn < row.length && _backColumn < row.length,
        )
        .map(
          (List<String> row) => ImportedFlashcard(
            front: row[_frontColumn].trim(),
            back: row[_backColumn].trim(),
          ),
        )
        .where(
          (ImportedFlashcard card) =>
              card.front.isNotEmpty && card.back.isNotEmpty,
        )
        .toList(growable: false);
  }

  Future<void> _save() async {
    final List<ImportedFlashcard> cards = _cards;
    final String title = _titleController.text.trim();
    if (title.isEmpty || cards.isEmpty || _frontColumn == _backColumn) return;
    if (cards.length > 450) {
      showCosmicSnackBar(
        context,
        'Import up to 450 flashcards at a time.',
        isError: true,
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
      showCosmicSnackBar(
        context,
        'Could not save the imported deck. Check your connection and try again.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> columns = _columnLabels;
    final List<ImportedFlashcard> preview = _cards.take(3).toList();
    final bool canImport =
        !_saving &&
        _parseError == null &&
        _frontColumn != _backColumn &&
        _cards.isNotEmpty;

    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Back',
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface,
                        foregroundColor: AppColors.deepPlum,
                        fixedSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.chevron_left_rounded, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Import CSV cards',
                            style: AppTypography.screenTitle(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.screenSubtitle(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: <Widget>[
                    CosmicEntrance(
                      index: 0,
                      child: CosmicCard(
                        showBackPlate: true,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: const BoxDecoration(
                                    color: AppColors.softLavender,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.table_chart_outlined,
                                    color: AppColors.cosmicViolet,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Import settings',
                                  style: AppTypography.sectionTitle(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _titleController,
                              style: AppTypography.body(),
                              decoration: const InputDecoration(
                                labelText: 'New deck title',
                              ),
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              key: ValueKey<String>(
                                'csv_delimiter_$_delimiter',
                              ),
                              initialValue: _delimiter,
                              decoration: const InputDecoration(
                                labelText: 'Delimiter',
                              ),
                              items: const <DropdownMenuItem<String>>[
                                DropdownMenuItem<String>(
                                  value: ',',
                                  child: Text('Comma (,)'),
                                ),
                                DropdownMenuItem<String>(
                                  value: ';',
                                  child: Text('Semicolon (;)'),
                                ),
                                DropdownMenuItem<String>(
                                  value: '\t',
                                  child: Text('Tab'),
                                ),
                              ],
                              onChanged: _saving
                                  ? null
                                  : (String? value) {
                                      if (value == null) return;
                                      setState(() {
                                        _delimiter = value;
                                        _parseRows();
                                      });
                                    },
                            ),
                            const SizedBox(height: 4),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              activeThumbColor: AppColors.cosmicViolet,
                              title: Text(
                                'First row contains column names',
                                style: AppTypography.body().copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              value: _hasHeader,
                              onChanged: _saving
                                  ? null
                                  : (bool value) =>
                                        setState(() => _hasHeader = value),
                            ),
                            if (columns.length >= 2) ...<Widget>[
                              const SizedBox(height: 6),
                              DropdownButtonFormField<int>(
                                key: ValueKey<String>(
                                  'csv_front_${_delimiter}_${_hasHeader}_$_frontColumn',
                                ),
                                initialValue: _frontColumn,
                                decoration: const InputDecoration(
                                  labelText: 'Question column',
                                ),
                                items: <DropdownMenuItem<int>>[
                                  for (int i = 0; i < columns.length; i++)
                                    DropdownMenuItem<int>(
                                      value: i,
                                      child: Text(columns[i]),
                                    ),
                                ],
                                onChanged: _saving
                                    ? null
                                    : (int? value) {
                                        if (value != null) {
                                          setState(() => _frontColumn = value);
                                        }
                                      },
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<int>(
                                key: ValueKey<String>(
                                  'csv_back_${_delimiter}_${_hasHeader}_$_backColumn',
                                ),
                                initialValue: _backColumn,
                                decoration: const InputDecoration(
                                  labelText: 'Answer column',
                                ),
                                items: <DropdownMenuItem<int>>[
                                  for (int i = 0; i < columns.length; i++)
                                    DropdownMenuItem<int>(
                                      value: i,
                                      child: Text(columns[i]),
                                    ),
                                ],
                                onChanged: _saving
                                    ? null
                                    : (int? value) {
                                        if (value != null) {
                                          setState(() => _backColumn = value);
                                        }
                                      },
                              ),
                            ],
                            if (_parseError != null) ...<Widget>[
                              const SizedBox(height: 12),
                              Text(
                                _parseError!,
                                style: AppTypography.caption(
                                  color: AppColors.destructiveRed,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 1,
                      child: CosmicCard(
                        showBackPlate: false,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    'Preview · ${_cards.length} cards',
                                    style: AppTypography.sectionTitle(),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warmCream,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${_cards.length} ready',
                                    style: AppTypography.caption(
                                      color: AppColors.warmCreamForeground,
                                    ).copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (preview.isEmpty)
                              Text(
                                'No complete question and answer rows found.',
                                style: AppTypography.bodyMuted(),
                              )
                            else
                              for (final ImportedFlashcard card in preview)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.softLavender,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.lavenderBorder,
                                    ),
                                  ),
                                  child: Text(
                                    '${card.front}  →  ${card.back}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body().copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    CosmicEntrance(
                      index: 2,
                      child: FilledButton.icon(
                        onPressed: canImport ? _save : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.cardSurface,
                          foregroundColor: AppColors.cosmicViolet,
                          disabledBackgroundColor: Colors.white.withValues(
                            alpha: 0.24,
                          ),
                          disabledForegroundColor: Colors.white.withValues(
                            alpha: 0.68,
                          ),
                          minimumSize: const Size(double.infinity, 54),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.cosmicViolet,
                                ),
                              )
                            : const Icon(Icons.file_download_done_outlined),
                        label: Text(
                          _saving
                              ? 'Importing…'
                              : 'Create deck and import cards',
                          style: AppTypography.cardTitle(
                            color: canImport
                                ? AppColors.cosmicViolet
                                : Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
