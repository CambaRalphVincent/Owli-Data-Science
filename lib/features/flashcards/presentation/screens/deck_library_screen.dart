import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../data/repositories/mock_study_repository.dart';
import '../../domain/models/deck.dart';
import '../../domain/repositories/study_repository.dart';
import 'create_deck_screen.dart';
import 'deck_details_screen.dart';

/// Cosmic Purple Study / Deck Library screen matching `Study_3.png`:
/// `"Let's go\nStudy!"` + mascot header, `"Featured deck"` hero card,
/// `"Study Decks"` section with `+ New Deck` and `Filter` pills, and straight
/// (`0°`) white deck cards.
class DeckLibraryScreen extends StatefulWidget {
  final StudyRepository? repository;
  final String? subjectId;
  final Widget Function(BuildContext, Deck)? detailsBuilder;
  final bool showBackground;

  // Backward-compatible mock preview.
  const DeckLibraryScreen({super.key, this.showBackground = true})
    : repository = null,
      subjectId = null,
      detailsBuilder = null;

  // Explicit repository injection.
  const DeckLibraryScreen.withRepository({
    super.key,
    required StudyRepository this.repository,
    required String this.subjectId,
    this.detailsBuilder,
    this.showBackground = true,
  });

  @override
  State<DeckLibraryScreen> createState() => DeckLibraryScreenState();
}

class DeckLibraryScreenState extends State<DeckLibraryScreen> {
  late final StudyRepository _repository;
  late final String _subjectId;
  late final Widget Function(BuildContext, Deck) _detailsBuilder;

  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(0.0);

  List<Deck> _decks = const <Deck>[];
  Map<String, int> _cardCounts = const <String, int>{};

  String _searchQuery = '';
  bool _showFilterSearch = false;

  bool _isLoading = false;
  bool _isNavigating = false;
  bool _hasError = false;

  bool get _isBusy => _isLoading || _isNavigating;

  int get _totalCardCount =>
      _cardCounts.values.fold(0, (int total, int count) => total + count);

  @override
  void initState() {
    super.initState();

    _repository = widget.repository ?? MockStudyRepository();
    _subjectId = widget.subjectId ?? 'mock-subject';
    _detailsBuilder =
        widget.detailsBuilder ??
        (_, Deck deck) => DeckDetailsScreen.withRepository(
          deck: deck,
          repository: _repository,
        );

    _loadDecks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollOffsetNotifier.dispose();
    super.dispose();
  }

  // ==================================================
  // ASYNCHRONOUS LIBRARY LOADING
  // ==================================================

  Future<void> _loadDecks() async {
    if (!mounted || _isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final List<Deck> decks = await _repository.fetchDecks();

      if (!mounted) {
        return;
      }

      final List<MapEntry<String, int>> entries = await Future.wait(
        decks.map((Deck deck) async {
          final cards = await _repository.fetchFlashcards(deckId: deck.id);
          return MapEntry<String, int>(deck.id, cards.length);
        }),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _decks = List<Deck>.unmodifiable(decks);
        _cardCounts = Map<String, int>.unmodifiable(
          Map<String, int>.fromEntries(entries),
        );
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Deck library load failed: ${error.runtimeType}');

      if (!mounted) {
        return;
      }

      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  // ==================================================
  // CREATE DECK
  // ==================================================

  /// Active repository backing this deck library.
  StudyRepository get repository => _repository;

  /// Active subject identifier used when creating decks from this library.
  String get subjectId => _subjectId;

  /// Reloads decks and card counts from [_repository].
  Future<void> reloadDecks() => _loadDecks();

  /// Opens the Create Deck flow from external triggers (e.g. Quick Actions).
  Future<void> openCreateDeck() => _createDeck();

  Future<void> _createDeck() async {
    if (_isBusy || _hasError) {
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    try {
      final DeckDraft? draft = await Navigator.of(context).push<DeckDraft>(
        MaterialPageRoute<DeckDraft>(
          builder: (_) => CreateDeckScreen(
            onSubmit: (DeckDraft draft) async {
              await _repository.createDeck(
                subjectId: _subjectId,
                title: draft.title,
                description: draft.description,
              );
            },
          ),
        ),
      );

      if (!mounted || draft == null) {
        return;
      }

      _searchController.clear();

      setState(() {
        _searchQuery = '';
      });

      showCosmicSnackBar(context, 'Deck created successfully!');

      // Reload only after confirmed creation.
      await _loadDecks();
    } finally {
      if (mounted) {
        setState(() {
          _isNavigating = false;
        });
      }
    }
  }

  // ==================================================
  // OPEN DECK DETAILS
  // ==================================================

  Future<void> _openDeck(Deck deck) async {
    if (_isBusy || _hasError) {
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => _detailsBuilder(context, deck),
        ),
      );

      if (!mounted) {
        return;
      }

      // Refresh after any changes in Deck Details.
      await _loadDecks();
    } finally {
      if (mounted) {
        setState(() {
          _isNavigating = false;
        });
      }
    }
  }

  void _toggleFilterSearch() {
    setState(() {
      _showFilterSearch = !_showFilterSearch;
      if (!_showFilterSearch && _searchQuery.isNotEmpty) {
        _searchController.clear();
        _searchQuery = '';
      }
    });
  }

  // ==================================================
  // SCREEN
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final Widget scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification notification) {
            if (widget.showBackground &&
                notification.metrics.axis == Axis.vertical) {
              final double next = notification.metrics.pixels;
              if (_scrollOffsetNotifier.value != next) {
                _scrollOffsetNotifier.value = next;
              }
            }
            return false;
          },
          child: RefreshIndicator(
            color: AppColors.primaryPurple,
            backgroundColor: AppColors.cardSurface,
            onRefresh: _loadDecks,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 116),
              children: <Widget>[
                const _StudyHeader(),
                const SizedBox(height: 16),
                ..._buildBodySections(),
              ],
            ),
          ),
        ),
      ),
    );

    if (!widget.showBackground) {
      return scaffold;
    }

    return ValueListenableBuilder<double>(
      valueListenable: _scrollOffsetNotifier,
      builder: (BuildContext context, double scrollOffset, Widget? child) {
        return CosmicBackground(
          scrollOffset: scrollOffset,
          child: child!,
        );
      },
      child: scaffold,
    );
  }

  List<Widget> _buildBodySections() {
    if (_isLoading) {
      return <Widget>[
        _buildSectionHeader(filteredCount: 0, showFilter: false),
        const SizedBox(height: 44),
        const Center(
          key: ValueKey('library_loading_state'),
          child: CircularProgressIndicator(color: Colors.white),
        ),
      ];
    }

    if (_hasError) {
      return <Widget>[
        _buildSectionHeader(filteredCount: 0, showFilter: false),
        const SizedBox(height: 18),
        _buildErrorState(),
      ];
    }

    final String query = _searchQuery.trim().toLowerCase();
    final List<Deck> filteredDecks = _decks.where((Deck deck) {
      return deck.title.toLowerCase().contains(query) ||
          deck.description.toLowerCase().contains(query);
    }).toList();

    final Deck? featuredDeck = _decks.isNotEmpty ? _decks.first : null;

    return <Widget>[
      if (featuredDeck != null) ...<Widget>[
        _buildFeaturedDeckCard(featuredDeck),
        const SizedBox(height: 22),
      ],

      _buildSectionHeader(filteredCount: filteredDecks.length),
      const SizedBox(height: 6),
      Text(
        '${_decks.length} ${_decks.length == 1 ? 'Deck' : 'Decks'} • '
        '$_totalCardCount flashcards to explore',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.78),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),

      if (_showFilterSearch) ...<Widget>[
        const SizedBox(height: 14),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.cosmicGradientBottom.withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: TextField(
            key: const ValueKey('deck_search_field'),
            controller: _searchController,
            onChanged: (String value) {
              setState(() {
                _searchQuery = value;
              });
            },
            style: const TextStyle(
              color: AppColors.deepPlum,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              hintText: 'Search your decks...',
              hintStyle: const TextStyle(
                color: AppColors.mutedPlum,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.primaryPurple,
                size: 20,
              ),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.mutedPlum,
                        size: 18,
                      ),
                    ),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
          ),
        ),
      ],

      const SizedBox(height: 16),

      if (filteredDecks.isEmpty)
        _buildEmptyState()
      else
        ...List<Widget>.generate(
          filteredDecks.length,
          (int index) => _buildDeckCard(filteredDecks[index], index),
        ),
    ];
  }

  Widget _buildSectionHeader({
    required int filteredCount,
    bool showFilter = true,
  }) {
    return Row(
      children: <Widget>[
        const Expanded(
          child: Text(
            'Study Decks',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('refresh_library_button'),
          tooltip: 'Refresh library',
          onPressed: _isBusy ? null : _loadDecks,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.14),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.35),
            fixedSize: const Size(38, 38),
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(Icons.refresh_rounded, size: 19),
        ),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('create_deck_button'),
          onPressed: _isBusy || _hasError ? null : _createDeck,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryPurple,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppColors.primaryPurple.withValues(
              alpha: 0.4,
            ),
            disabledForegroundColor: Colors.white.withValues(alpha: 0.6),
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: const StadiumBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            '+ New Deck',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
        if (showFilter) ...<Widget>[
          const SizedBox(width: 8),
          FilledButton(
            key: const ValueKey('study_filter_button'),
            onPressed: _toggleFilterSearch,
            style: FilledButton.styleFrom(
              backgroundColor: _showFilterSearch
                  ? AppColors.warmCream
                  : AppColors.cardSurface,
              foregroundColor: _showFilterSearch
                  ? AppColors.warmCreamForeground
                  : AppColors.deepPlum,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: const StadiumBorder(),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Filter',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }

  // ==================================================
  // FEATURED DECK CARD
  // ==================================================

  Widget _buildFeaturedDeckCard(Deck deck) {
    final int cardCount = _cardCounts[deck.id] ?? 0;
    final String subtitle = deck.description.isNotEmpty
        ? '${deck.description} · $cardCount ${cardCount == 1 ? 'card' : 'cards'}'
        : '$cardCount ${cardCount == 1 ? 'card' : 'cards'}';

    return CosmicEntrance(
      index: 0,
      child: CosmicCard(
        key: const ValueKey('featured_deck_card'),
      showBackPlate: true,
      enableShimmer: true,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      onTap: _isBusy ? null : () => _openDeck(deck),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Featured deck',
                  style: TextStyle(
                    color: AppColors.mutedPlum,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  deck.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.deepPlum,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.mutedPlum,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Material(
                color: AppColors.primaryPurple,
                shape: const CircleBorder(),
                elevation: 4,
                shadowColor: AppColors.primaryPurple.withValues(alpha: 0.45),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey('featured_deck_play_button'),
                  onTap: _isBusy ? null : () => _openDeck(deck),
                  child: const SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Study',
                style: TextStyle(
                  color: AppColors.primaryPurple,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    );
  }

  // ==================================================
  // DECK CARD (0° STRAIGHT WHITE CARD)
  // ==================================================

  Widget _buildDeckCard(Deck deck, int index) {
    final int cardCount = _cardCounts[deck.id] ?? 0;
    final bool warmAccent = index.isOdd;
    final Color iconBg = warmAccent
        ? AppColors.warmCream
        : AppColors.softLavender;
    final Color iconFg = warmAccent
        ? AppColors.warmCreamForeground
        : AppColors.primaryPurple;

    return CosmicEntrance(
      key: ValueKey<String>('deck_entrance_${deck.id}'),
      index: index + 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: CosmicCard(
        key: ValueKey('library_deck_${deck.id}'),
        showBackPlate: false,
        borderRadius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        onTap: _isBusy ? null : () => _openDeck(deck),
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.style_rounded, color: iconFg, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    deck.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.deepPlum,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (deck.description.isNotEmpty) ...<Widget>[
                    Text(
                      deck.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.mutedPlum,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    '$cardCount ${cardCount == 1 ? 'card' : 'cards'}',
                    style: const TextStyle(
                      color: AppColors.primaryPurple,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: _isBusy ? null : () => _openDeck(deck),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                shape: const StadiumBorder(),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Study',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  // ==================================================
  // EMPTY & ERROR STATES
  // ==================================================

  Widget _buildEmptyState() {
    return CosmicCard(
      showBackPlate: false,
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      child: Column(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.softLavender,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              _decks.isEmpty ? Icons.style_outlined : Icons.search_off_rounded,
              size: 28,
              color: AppColors.primaryPurple,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _decks.isEmpty ? 'No decks yet' : 'No decks found',
            key: const ValueKey('library_empty_state'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.deepPlum,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _decks.isEmpty
                ? 'Create your first study deck to start flipping flashcards.'
                : 'Try another search term to find your deck.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedPlum,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return CosmicCard(
      key: const ValueKey('library_error_state'),
      showBackPlate: false,
      borderRadius: 24,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.destructiveRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              size: 30,
              color: AppColors.destructiveRed,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Unable to load your decks',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.deepPlum,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedPlum,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const ValueKey('retry_library_button'),
            onPressed: _isBusy ? null : _loadDecks,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              foregroundColor: Colors.white,
              minimumSize: const Size(140, 46),
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Retry',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudyHeader extends StatelessWidget {
  const _StudyHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        const Expanded(
          child: Text(
            "Let's go\nStudy!",
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.4,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 122,
          height: 106,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: const <Widget>[
              OwliMascotBadge.header(),
              Positioned(
                left: -14,
                top: 10,
                child: _StudyHeaderPill(
                  label: 'Keep it up!',
                  dotColor: AppColors.goldAccent,
                  tiltDegrees: -3.0,
                ),
              ),
              Positioned(
                right: -6,
                bottom: 4,
                child: _StudyHeaderPill(
                  label: 'Time to study',
                  dotColor: AppColors.cosmicAqua,
                  tiltDegrees: 3.0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StudyHeaderPill extends StatelessWidget {
  const _StudyHeaderPill({
    required this.label,
    required this.dotColor,
    required this.tiltDegrees,
  });

  final String label;
  final Color dotColor;
  final double tiltDegrees;

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: 0.72,
      child: FloatingTagPill(
        label: label,
        dotColor: dotColor,
        tiltDegrees: tiltDegrees,
      ),
    );
  }
}
