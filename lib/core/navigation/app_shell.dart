import 'package:material_ui/material_ui.dart';

import '../../features/account/presentation/screens/account_screen.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/flashcards/data/repositories/mock_study_repository.dart';
import '../../features/flashcards/data/services/local_ai_study_service.dart';
import '../../features/flashcards/domain/models/study_progress.dart';
import '../../features/flashcards/domain/repositories/study_repository.dart';
import '../../features/flashcards/domain/services/ai_study_service.dart';
import '../../features/flashcards/domain/services/flashcard_generator_service.dart';
import '../../features/flashcards/presentation/screens/ai_study_screen.dart';
import '../../features/flashcards/presentation/screens/create_deck_screen.dart';
import '../../features/flashcards/presentation/screens/deck_library_screen.dart';
import '../../features/flashcards/presentation/screens/review_generated_cards_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/home/presentation/screens/global_search_screen.dart';
import '../../features/notes/data/notes_repository.dart';
import '../../features/notes/domain/models/note_item.dart';
import '../../features/notes/presentation/screens/notes_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/cosmic_background.dart';
import '../widgets/cosmic_motion.dart';
import 'quick_actions_sheet.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initialIndex = 0,
    this.studyRepository,
    this.studySubjectId,
    this.flashcardGeneratorService,
    this.aiStudyService,
    this.notesRepository,
    this.profileName,
  }) : assert(studyRepository == null || studySubjectId != null);

  final int initialIndex;
  final StudyRepository? studyRepository;
  final String? studySubjectId;
  final FlashcardGeneratorService? flashcardGeneratorService;
  final AiStudyService? aiStudyService;
  final NotesRepository? notesRepository;
  final String? profileName;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  late int _index = widget.initialIndex;
  late int _previousIndex = widget.initialIndex;
  int _slideDirection = 1;
  bool _isQuickActionsOpen = false;
  int _notesCount = 0;
  int _decksCount = 0;
  int _learnedCount = 0;
  int _totalCardsCount = 0;
  String? _activeDeckTitle;
  int _activeDeckCardCount = 0;
  List<HomeRecentNote> _recentNotes = const <HomeRecentNote>[];

  final PageStorageBucket _pageStorageBucket = PageStorageBucket();
  final GlobalKey<NotesScreenState> _notesKey = GlobalKey<NotesScreenState>();
  GlobalKey<DeckLibraryScreenState> _deckLibraryKey =
      GlobalKey<DeckLibraryScreenState>();

  final List<double> _tabScrollOffsets = <double>[0.0, 0.0, 0.0, 0.0];
  final ValueNotifier<double> _activeScrollOffsetNotifier =
      ValueNotifier<double>(0.0);

  late final AnimationController _tabController;
  late final CurvedAnimation _tabAnimation;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: 1.0,
    )..addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _previousIndex = _index;
        });
      }
    });
    _tabAnimation = CurvedAnimation(
      parent: _tabController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studyRepository != widget.studyRepository ||
        oldWidget.studyRepository?.userId != widget.studyRepository?.userId ||
        oldWidget.studySubjectId != widget.studySubjectId) {
      _deckLibraryKey = GlobalKey<DeckLibraryScreenState>();
    }
  }

  @override
  void dispose() {
    _activeScrollOffsetNotifier.dispose();
    _tabAnimation.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await _notesKey.currentState?.stopSyncing();
    await AuthRepository().signOut();
  }

  void _selectTab(int index) {
    if (index == 0 || index == 3) _loadDashboardData();
    if (index == _index) return;
    setState(() {
      _previousIndex = _index;
      _slideDirection = index > _index ? 1 : -1;
      _index = index;
    });
    _activeScrollOffsetNotifier.value = _tabScrollOffsets[index];
    _tabController.forward(from: 0.0);
  }

  Future<void> _loadDashboardData() async {
    final repository = widget.studyRepository;
    final notesRepository = widget.notesRepository;
    if (repository == null || notesRepository == null) return;

    try {
      final notes = await notesRepository.fetchNotes();
      final subjects = await notesRepository.fetchSubjects();
      final decks = await repository.fetchDecks();
      final cardGroups = await Future.wait(
        decks.map((deck) => repository.fetchFlashcards(deckId: deck.id)),
      );
      final progressGroups = await Future.wait(
        decks.map((deck) => repository.fetchProgress(deckId: deck.id)),
      );
      if (!mounted) return;

      final totalCards = cardGroups.fold<int>(0, (sum, cards) => sum + cards.length);
      final learned = progressGroups
          .expand((records) => records)
          .where((record) => record.lastResult == StudyResult.gotIt)
          .length;
      final subjectNames = {for (final subject in subjects) subject.id: subject.name};
      final recentNotes = notes.take(2).map((note) => HomeRecentNote(
        title: note.title,
        subject: subjectNames[note.subjectId] ?? 'Subject',
        editedLabel: 'Edited ${note.formattedLastEdited()}',
      )).toList(growable: false);

      setState(() {
        _notesCount = notes.length;
        _decksCount = decks.length;
        _learnedCount = learned;
        _totalCardsCount = totalCards;
        _activeDeckTitle = decks.isEmpty ? 'No decks yet' : decks.first.title;
        _activeDeckCardCount = cardGroups.isEmpty ? 0 : cardGroups.first.length;
        _recentNotes = recentNotes;
      });
    } catch (_) {
      // Keep the dashboard usable if a stats read fails; feature screens show
      // their own actionable errors when users open them.
    }
  }

  Future<void> _openGlobalSearch() async {
    final NotesRepository? notesRepository = widget.notesRepository;
    final StudyRepository? studyRepository = widget.studyRepository;
    if (notesRepository == null || studyRepository == null) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GlobalSearchScreen(
          notesRepository: notesRepository,
          studyRepository: studyRepository,
          onOpenNotes: () => _selectTab(1),
          onOpenDecks: () => _selectTab(2),
        ),
      ),
    );
  }

  Future<void> _openQuickActions() async {
    if (_isQuickActionsOpen) return;

    final List<NoteItem> savedNotes =
        _notesKey.currentState?.currentNotes ?? const <NoteItem>[];

    setState(() => _isQuickActionsOpen = true);
    QuickActionsSheetResult? result;
    try {
      result = await showQuickActionsSheet(
        context,
        availableNotes: savedNotes,
        generatorService: widget.flashcardGeneratorService,
      );
    } finally {
      if (mounted) {
        setState(() => _isQuickActionsOpen = false);
      }
    }

    if (!mounted || result == null) return;

    switch (result) {
      case QuickActionShortcutResult(:final QuickActionType action):
        switch (action) {
          case QuickActionType.newNote:
            _selectTab(1);
            await _notesKey.currentState?.openNewNote();
          case QuickActionType.newDeck:
            _selectTab(2);
            final DeckLibraryScreenState? deckState =
                _deckLibraryKey.currentState;
            if (deckState != null) {
              await deckState.openCreateDeck();
            } else {
              await Navigator.of(context).push<DeckDraft>(
                MaterialPageRoute<DeckDraft>(
                  builder: (_) => const CreateDeckScreen(),
                ),
              );
            }
          case QuickActionType.newSubject:
            _selectTab(1);
            await _notesKey.currentState?.openNewSubjectDialog();
        }
      case GeneratedFlashcardsResult(
        :final NoteItem sourceNote,
        :final List<GeneratedFlashcardDraft> drafts,
      ):
        final DeckLibraryScreenState? deckState = _deckLibraryKey.currentState;
        final StudyRepository repository =
            widget.studyRepository ??
            deckState?.repository ??
            MockStudyRepository();
        final String subjectId =
            widget.studySubjectId ?? deckState?.subjectId ?? 'mock-subject';

        final int? savedCount = await Navigator.of(context).push<int>(
          MaterialPageRoute<int>(
            builder: (_) => ReviewGeneratedCardsScreen(
              sourceNoteTitle: sourceNote.title,
              initialDrafts: drafts,
              repository: repository,
              subjectId: subjectId,
            ),
          ),
        );

        if (!mounted || savedCount == null) return;
        _selectTab(2);
        await _deckLibraryKey.currentState?.reloadDecks();
      case AiStudyRequestedResult(:final NoteItem sourceNote):
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => AiStudyScreen(
              note: sourceNote,
              service: widget.aiStudyService ?? const LocalAiStudyService(),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final StudyRepository? repository = widget.studyRepository;

    final List<Widget> tabs = <Widget>[
      HomeScreen(
        key: const PageStorageKey<String>('tab_home'),
        showBackground: false,
        displayName: widget.profileName,
        onViewAllNotes: () => _selectTab(1),
        onSearch: widget.notesRepository == null || repository == null
            ? null
            : _openGlobalSearch,
        onResumeStudy: () => _selectTab(2),
        activeDeckTitle: _activeDeckTitle,
        activeDeckCardCount: _activeDeckCardCount,
        recentNotes: _recentNotes,
        notesCount: _notesCount,
        decksCount: _decksCount,
        learnedCount: _learnedCount,
        totalCardsCount: _totalCardsCount,
      ),
      NotesScreen(
        key: _notesKey,
        repository: widget.notesRepository,
        showBackground: false,
      ),
      if (repository == null)
        DeckLibraryScreen(
          key: _deckLibraryKey,
          showBackground: false,
        )
      else
        DeckLibraryScreen.withRepository(
          key: _deckLibraryKey,
          repository: repository,
          subjectId: widget.studySubjectId!,
          showBackground: false,
        ),
      AccountScreen(
        key: const PageStorageKey<String>('tab_account'),
        displayName: widget.profileName,
        onSignOutAsync: _signOut,
        showBackground: false,
        notesCount: _notesCount,
        decksCount: _decksCount,
        learnedCount: _learnedCount,
      ),
    ];

    final Listenable skyRepaint = Listenable.merge(<Listenable>[
      _tabAnimation,
      _activeScrollOffsetNotifier,
    ]);

    return Scaffold(
      backgroundColor: AppColors.cosmicGradientBottom,
      extendBody: true,
      body: PageStorage(
        bucket: _pageStorageBucket,
        child: AnimatedBuilder(
          animation: skyRepaint,
          builder: (BuildContext context, Widget? _) {
            final double t = _tabAnimation.value;
            final bool isTransitioning =
                _tabController.isAnimating && _previousIndex != _index;

            final double startSkyX = -_previousIndex * 18.0;
            final double targetSkyX = -_index * 18.0;
            final double skyParallaxX = isTransitioning
                ? startSkyX + ((targetSkyX - startSkyX) * t)
                : targetSkyX;

            final double startScrollY = _tabScrollOffsets[_previousIndex];
            final double targetScrollY = _tabScrollOffsets[_index];
            final double skyScrollY = isTransitioning
                ? startScrollY + ((targetScrollY - startScrollY) * t)
                : targetScrollY;

            // Keep the active (incoming) tab last so it glides over the
            // receding outgoing tab while sharing the persistent cosmic sky.
            // Each child carries a stable ValueKey<int>(i) so Flutter moves
            // elements in place without unmounting or resetting tab state.
            final List<int> paintOrder = <int>[
              for (int i = 0; i < tabs.length; i++)
                if (i != _index) i,
              _index,
            ];

            return CosmicBackground(
              key: const ValueKey<String>('app_shell_shared_sky'),
              scrollOffset: skyScrollY,
              horizontalParallax: skyParallaxX,
              child: Stack(
                fit: StackFit.expand,
                children: paintOrder.map((int i) {
                  final bool isCurrent = i == _index;
                  final bool isOutgoing =
                      isTransitioning && i == _previousIndex;
                  final bool isVisible = isCurrent || isOutgoing;

                  double dxFraction = 0.0;
                  double scale = 1.0;
                  double opacity = 1.0;

                  if (isTransitioning) {
                    if (isCurrent) {
                      // Incoming tab glides across the shared sky at 1.0
                      // opacity while settling from 0.96 -> 1.0 scale.
                      dxFraction = _slideDirection * (1.0 - t);
                      scale = 0.96 + (0.04 * t);
                      opacity = 1.0;
                    } else if (isOutgoing) {
                      // Outgoing foreground drifts back, scales to 0.93, and
                      // dissolves cleanly so cards never ghost behind the
                      // incoming tab over the transparent shared sky.
                      dxFraction = -_slideDirection * 0.28 * t;
                      scale = 1.0 - (0.07 * t);
                      opacity = (1.0 - (t * 1.25)).clamp(0.0, 1.0);
                    }
                  }

                  return Offstage(
                    key: ValueKey<int>(i),
                    offstage: !isVisible,
                    child: TickerMode(
                      enabled: isVisible,
                      child: IgnorePointer(
                        ignoring: !isCurrent,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (ScrollNotification notification) {
                            if (notification.metrics.axis == Axis.vertical) {
                              final double pixels =
                                  notification.metrics.pixels;
                              if (_tabScrollOffsets[i] != pixels) {
                                _tabScrollOffsets[i] = pixels;
                                if (i == _index) {
                                  _activeScrollOffsetNotifier.value = pixels;
                                }
                              }
                            }
                            return false;
                          },
                          child: CosmicTabTransitionScope(
                            progress: isTransitioning && isCurrent ? t : 1.0,
                            slideDirection: _slideDirection,
                            isIncoming: isTransitioning && isCurrent,
                            child: FractionalTranslation(
                              key: ValueKey<String>('tab_slide_$i'),
                              translation: Offset(dxFraction, 0.0),
                              child: Transform.scale(
                                key: ValueKey<String>('tab_scale_$i'),
                                scale: scale,
                                child: Opacity(
                                  key: ValueKey<String>('tab_opacity_$i'),
                                  opacity: opacity.clamp(0.0, 1.0),
                                  child: tabs[i],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: _CosmicFloatingNavBar(
        selectedIndex: _index,
        isQuickActionsOpen: _isQuickActionsOpen,
        onTabSelected: _selectTab,
        onQuickActionsPressed: _openQuickActions,
      ),
    );
  }
}

class _CosmicFloatingNavBar extends StatelessWidget {
  const _CosmicFloatingNavBar({
    required this.selectedIndex,
    required this.isQuickActionsOpen,
    required this.onTabSelected,
    required this.onQuickActionsPressed,
  });

  final int selectedIndex;
  final bool isQuickActionsOpen;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onQuickActionsPressed;

  static const double _barHeight = 64;
  static const double _fabSize = 60;
  static const double _protrusion = 22;

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return SizedBox(
      height: _barHeight + _protrusion + bottomInset,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: <Widget>[
          Container(
            height: _barHeight + bottomInset,
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + bottomInset),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppSpacing.radiusCard),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.cosmicGradientBottom.withValues(alpha: 0.24),
                  blurRadius: 24,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _NavPillTab(
                    label: 'Home',
                    isSelected: selectedIndex == 0,
                    onTap: () => onTabSelected(0),
                  ),
                ),
                Expanded(
                  child: _NavPillTab(
                    label: 'Notes',
                    isSelected: selectedIndex == 1,
                    onTap: () => onTabSelected(1),
                  ),
                ),
                const SizedBox(width: _fabSize + 10),
                Expanded(
                  child: _NavPillTab(
                    label: 'Study',
                    isSelected: selectedIndex == 2,
                    onTap: () => onTabSelected(2),
                  ),
                ),
                Expanded(
                  child: _NavPillTab(
                    label: 'Account',
                    isSelected: selectedIndex == 3,
                    onTap: () => onTabSelected(3),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            child: _CenterQuickActionButton(
              size: _fabSize,
              isOpen: isQuickActionsOpen,
              onPressed: onQuickActionsPressed,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavPillTab extends StatelessWidget {
  const _NavPillTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 40,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primaryPurple : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.mutedPlum,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterQuickActionButton extends StatefulWidget {
  const _CenterQuickActionButton({
    required this.size,
    required this.isOpen,
    required this.onPressed,
  });

  final double size;
  final bool isOpen;
  final VoidCallback onPressed;

  @override
  State<_CenterQuickActionButton> createState() =>
      _CenterQuickActionButtonState();
}

class _CenterQuickActionButtonState extends State<_CenterQuickActionButton> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Quick Actions',
      child: Semantics(
        button: true,
        label: 'Quick Actions',
        child: AnimatedScale(
          scale: _isPressed ? 0.93 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOutCubic,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryPurple,
              border: Border.all(
                color: AppColors.cardSurface,
                width: 4,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.primaryPurple.withValues(alpha: 0.36),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('quick_actions_button'),
                onTap: widget.onPressed,
                onHighlightChanged: _setPressed,
                customBorder: const CircleBorder(),
                child: Center(
                  child: AnimatedRotation(
                    key: const ValueKey('quick_actions_icon_rotation'),
                    turns: widget.isOpen ? 0.125 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
