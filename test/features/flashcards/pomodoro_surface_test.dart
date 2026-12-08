import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:owli/core/navigation/app_shell.dart';
import 'package:owli/core/navigation/quick_actions_sheet.dart';
import 'package:owli/core/theme/app_theme.dart';
import 'package:owli/features/flashcards/data/repositories/mock_study_repository.dart';
import 'package:owli/features/flashcards/domain/services/pomodoro_timer_controller.dart';
import 'package:owli/features/flashcards/presentation/screens/deck_library_screen.dart';
import 'package:owli/features/flashcards/presentation/screens/study_tools_screen.dart';
import 'package:owli/features/home/presentation/screens/home_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    PomodoroTimerController.instance.resetForTest();
  });

  group('HomeScreen Pomodoro & Streaks surface', () {
    testWidgets(
      'shows streak pill and Focus & Streaks card, starts focus in 1 tap, and opens study tools',
      (WidgetTester tester) async {
        int openedToolsCount = 0;

        await tester.binding.setSurfaceSize(const Size(430, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: HomeScreen(
              displayName: 'Alex',
              streakDays: 4,
              todayFocusMinutes: 25,
              weeklyFocusMinutes: 75,
              weeklyFocusGoalMinutes: 120,
              onOpenStudyTools: () => openedToolsCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('home_streak_pill')), findsOneWidget);
        expect(find.text('🔥 4d streak'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_focus_card')), findsOneWidget);
        expect(find.text('Focus & Streaks'), findsOneWidget);
        expect(find.text('25 min today'), findsOneWidget);
        expect(find.text('75 / 120 min wk'), findsOneWidget);
        expect(find.text('Start 25m Focus'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('home_streak_pill')));
        await tester.pump();
        expect(openedToolsCount, 1);

        await tester.tap(find.byKey(const ValueKey('home_start_focus_button')));
        await tester.pump();

        expect(PomodoroTimerController.instance.isRunning, isTrue);
        expect(
          find.byKey(const ValueKey('home_focus_live_countdown')),
          findsOneWidget,
        );
        expect(find.text('Open Timer'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('home_open_timer_button')));
        await tester.pump();
        expect(openedToolsCount, 2);

        PomodoroTimerController.instance.resetForTest();
        await tester.pump();
      },
    );

    testWidgets('shows Start streak CTA when streak is zero', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const HomeScreen(displayName: 'Alex', streakDays: 0),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('🔥 Start streak'), findsOneWidget);
    });
  });

  group('AppShell persistent mini-timer bar & shortcuts', () {
    testWidgets(
      'hides mini-timer bar when idle, persists across tabs when active, toggles pause/resume, and opens StudyToolsScreen',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const AppShell(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsNothing,
        );

        // Start a focus session directly from Home.
        await tester.tap(find.byKey(const ValueKey('home_start_focus_button')));
        await tester.pump();

        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsOneWidget,
        );
        expect(find.text('• Focus'), findsOneWidget);

        // Switch across Notes, Study, and Account tabs — mini-timer stays docked.
        await tester.tap(find.text('Notes').last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsOneWidget,
        );

        await tester.tap(find.text('Study').last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsOneWidget,
        );

        await tester.tap(find.text('Account').last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsOneWidget,
        );

        // Pause via mini-timer bar.
        await tester.tap(find.byKey(const ValueKey('mini_timer_toggle_button')));
        await tester.pump();
        expect(PomodoroTimerController.instance.isRunning, isFalse);
        expect(PomodoroTimerController.instance.isPaused, isTrue);
        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsOneWidget,
        );
        expect(find.text('• Focus paused'), findsOneWidget);

        // Resume via mini-timer bar.
        await tester.tap(find.byKey(const ValueKey('mini_timer_toggle_button')));
        await tester.pump();
        expect(PomodoroTimerController.instance.isRunning, isTrue);

        // Open full StudyToolsScreen from mini-timer bar.
        await tester.tap(find.byKey(const ValueKey('mini_timer_open_button')));
        await tester.pumpAndSettle();
        expect(find.byType(StudyToolsScreen), findsOneWidget);

        // Reset timer from StudyToolsScreen and return to AppShell -> bar hides.
        final Finder resetBtn = find.byKey(
          const ValueKey('study_tools_reset_timer_button'),
        );
        await tester.scrollUntilVisible(
          resetBtn,
          250,
          scrollable: find.descendant(
            of: find.byType(StudyToolsScreen),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.ensureVisible(resetBtn);
        await tester.pumpAndSettle();
        await tester.tap(resetBtn);
        await tester.pump();
        expect(PomodoroTimerController.instance.isActive, isFalse);

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pomodoro_mini_timer_bar')),
          findsNothing,
        );
      },
    );

    testWidgets('QuickActionsSheet Focus Timer shortcut opens StudyToolsScreen', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AppShell(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_actions_button')));
      await tester.pumpAndSettle();

      expect(find.byType(QuickActionsSheet), findsOneWidget);
      expect(find.text('Focus Timer'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quick_action_focus_timer')));
      await tester.pumpAndSettle();

      expect(find.byType(StudyToolsScreen), findsOneWidget);
    });

    testWidgets(
      'DeckLibraryScreen Pomodoro & Streaks header chip opens StudyToolsScreen directly',
      (WidgetTester tester) async {
        final MockStudyRepository repository = MockStudyRepository();

        await tester.binding.setSurfaceSize(const Size(430, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: DeckLibraryScreen.withRepository(
              repository: repository,
              subjectId: 'subj-1',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder chip = find.byKey(
          const ValueKey('study_pomodoro_streaks_chip'),
        );
        expect(chip, findsOneWidget);
        expect(find.text('Pomodoro & Streaks'), findsOneWidget);

        await tester.tap(chip);
        await tester.pumpAndSettle();

        expect(find.byType(StudyToolsScreen), findsOneWidget);
      },
    );
  });
}
