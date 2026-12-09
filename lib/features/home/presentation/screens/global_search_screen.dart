import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../../flashcards/domain/models/deck.dart';
import '../../../flashcards/domain/models/flashcard.dart';
import '../../../flashcards/domain/repositories/study_repository.dart';
import '../../../notes/data/notes_repository.dart';
import '../../../notes/domain/models/note_item.dart';

enum _SearchResultType { note, deck, card }

class _SearchResult {
  const _SearchResult({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.searchText,
  });

  final _SearchResultType type;
  final String title;
  final String subtitle;
  final String searchText;
}

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({
    super.key,
    required this.notesRepository,
    required this.studyRepository,
    required this.onOpenNotes,
    required this.onOpenDecks,
  });

  final NotesRepository notesRepository;
  final StudyRepository studyRepository;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenDecks;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  List<_SearchResult> _index = const <_SearchResult>[];
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadIndex();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadIndex() async {
    try {
      final List<Object> base = await Future.wait<Object>(<Future<Object>>[
        widget.notesRepository.fetchNotes(),
        widget.notesRepository.fetchSubjects(),
        widget.studyRepository.fetchDecks(),
      ]);
      final List<NoteItem> notes = base[0] as List<NoteItem>;
      final List<SubjectItem> subjects = base[1] as List<SubjectItem>;
      final List<Deck> decks = base[2] as List<Deck>;
      final Map<String, String> subjectNames = <String, String>{
        for (final SubjectItem subject in subjects) subject.id: subject.name,
      };
      final List<_SearchResult> results = <_SearchResult>[
        for (final NoteItem note in notes)
          _SearchResult(
            type: _SearchResultType.note,
            title: note.title.isEmpty ? 'Untitled note' : note.title,
            subtitle: 'Note · ${subjectNames[note.subjectId] ?? 'Subject'}',
            searchText:
                '${note.title} ${note.body} ${note.tags.join(' ')} '
                '${subjectNames[note.subjectId] ?? ''}',
          ),
        for (final Deck deck in decks)
          _SearchResult(
            type: _SearchResultType.deck,
            title: deck.title,
            subtitle: 'Deck · ${deck.description}',
            searchText: '${deck.title} ${deck.description}',
          ),
      ];
      final List<List<Flashcard>> cardsByDeck = await Future.wait(
        decks.map(
          (Deck deck) =>
              widget.studyRepository.fetchFlashcards(deckId: deck.id),
        ),
      );
      for (int i = 0; i < decks.length; i++) {
        final Deck deck = decks[i];
        for (final Flashcard card in cardsByDeck[i]) {
          results.add(
            _SearchResult(
              type: _SearchResultType.card,
              title: card.front,
              subtitle: 'Card · ${deck.title} · ${card.back}',
              searchText: '${card.front} ${card.back} ${deck.title}',
            ),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _index = List<_SearchResult>.unmodifiable(results);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  List<_SearchResult> get _matches {
    final String query = _controller.text.trim().toLowerCase();
    if (query.isEmpty) return const <_SearchResult>[];
    return _index
        .where(
          (_SearchResult result) =>
              result.searchText.toLowerCase().contains(query),
        )
        .take(100)
        .toList(growable: false);
  }

  void _openResult(_SearchResult result) {
    Navigator.of(context).pop();
    if (result.type == _SearchResultType.note) {
      widget.onOpenNotes();
    } else {
      widget.onOpenDecks();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<_SearchResult> matches = _matches;
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                    child: Row(
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.cardSurface,
                            foregroundColor: AppColors.deepPlum,
                            fixedSize: const Size(44, 44),
                            padding: EdgeInsets.zero,
                          ),
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Search everything',
                                style: AppTypography.screenTitle(),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Notes, decks, and flashcards',
                                style: AppTypography.screenSubtitle(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      style: AppTypography.body().copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.cardSurface,
                        hintText: 'Search notes, decks, and cards',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.cosmicViolet,
                        ),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _controller.clear();
                                  setState(() {});
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.mutedPlum,
                                ),
                              ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: CosmicCard(
                                showBackPlate: false,
                                child: Text(
                                  'Could not load searchable content. Check your connection and try again.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.body(),
                                ),
                              ),
                            ),
                          )
                        : _controller.text.trim().isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: CosmicCard(
                                showBackPlate: false,
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Container(
                                      width: 52,
                                      height: 52,
                                      decoration: const BoxDecoration(
                                        color: AppColors.softLavender,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.cosmicViolet,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Search titles, note text, tags, and flashcards.',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.bodyMuted(),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : matches.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: CosmicCard(
                                showBackPlate: false,
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'No matching notes, decks, or cards.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodyMuted(),
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                            itemCount: matches.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              final _SearchResult result = matches[index];
                              final (IconData icon, Color fg, Color bg) =
                                  switch (result.type) {
                                    _SearchResultType.note => (
                                      Icons.description_outlined,
                                      AppColors.cosmicViolet,
                                      AppColors.softLavender,
                                    ),
                                    _SearchResultType.deck => (
                                      Icons.style_outlined,
                                      AppColors.warmGold,
                                      AppColors.warmCream,
                                    ),
                                    _SearchResultType.card => (
                                      Icons.quiz_outlined,
                                      const Color(0xFF0891B2),
                                      const Color(0xFFE0FAFE),
                                    ),
                                  };
                              return CosmicCard(
                                showBackPlate: false,
                                borderRadius: 22,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                onTap: () => _openResult(result),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: bg,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(icon, color: fg, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            result.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.cardTitle(),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            result.subtitle,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.bodyMuted(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppColors.mutedPlum,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
