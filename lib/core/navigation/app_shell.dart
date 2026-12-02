import 'package:material_ui/material_ui.dart';

import '../../features/account/presentation/screens/account_screen.dart';
import '../../features/flashcards/domain/repositories/study_repository.dart';
import '../../features/flashcards/presentation/screens/create_deck_screen.dart';
import '../../features/flashcards/presentation/screens/deck_library_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/notes/presentation/screens/notes_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'quick_actions_sheet.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initialIndex = 0,
    this.studyRepository,
    this.studySubjectId,
  }) : assert(studyRepository == null || studySubjectId != null);

  final int initialIndex;
  final StudyRepository? studyRepository;
  final String? studySubjectId;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _index = widget.initialIndex;

  final GlobalKey<NotesScreenState> _notesKey = GlobalKey<NotesScreenState>();
  GlobalKey<DeckLibraryScreenState> _deckLibraryKey =
      GlobalKey<DeckLibraryScreenState>();

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studyRepository != widget.studyRepository ||
        oldWidget.studyRepository?.userId != widget.studyRepository?.userId ||
        oldWidget.studySubjectId != widget.studySubjectId) {
      _deckLibraryKey = GlobalKey<DeckLibraryScreenState>();
    }
  }

  void _selectTab(int index) {
    setState(() => _index = index);
  }

  Future<void> _openQuickActions() async {
    final QuickActionType? selected = await showQuickActionsSheet(context);
    if (!mounted || selected == null) return;

    switch (selected) {
      case QuickActionType.newNote:
        _selectTab(1);
        await _notesKey.currentState?.openNewNote();
      case QuickActionType.newDeck:
        _selectTab(2);
        final DeckLibraryScreenState? deckState = _deckLibraryKey.currentState;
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
  }

  @override
  Widget build(BuildContext context) {
    final StudyRepository? repository = widget.studyRepository;

    final List<Widget> tabs = <Widget>[
      HomeScreen(
        onViewAllNotes: () => _selectTab(1),
        onResumeStudy: () => _selectTab(2),
      ),
      NotesScreen(key: _notesKey),
      if (repository == null)
        DeckLibraryScreen(key: _deckLibraryKey)
      else
        DeckLibraryScreen.withRepository(
          key: _deckLibraryKey,
          repository: repository,
          subjectId: widget.studySubjectId!,
        ),
      const AccountScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: _CosmicFloatingNavBar(
        selectedIndex: _index,
        onTabSelected: _selectTab,
        onQuickActionsPressed: _openQuickActions,
      ),
    );
  }
}

class _CosmicFloatingNavBar extends StatelessWidget {
  const _CosmicFloatingNavBar({
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onQuickActionsPressed,
  });

  final int selectedIndex;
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

class _CenterQuickActionButton extends StatelessWidget {
  const _CenterQuickActionButton({
    required this.size,
    required this.onPressed,
  });

  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Quick Actions',
      child: Semantics(
        button: true,
        label: 'Quick Actions',
        child: Container(
          width: size,
          height: size,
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
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: const Center(
                child: Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
