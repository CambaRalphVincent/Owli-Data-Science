import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:owli/core/theme/app_theme.dart';
import 'package:owli/core/widgets/cosmic_widgets.dart';
import 'package:owli/features/account/presentation/screens/account_screen.dart';
import 'package:owli/features/auth/presentation/email_verification_screen.dart';
import 'package:owli/features/flashcards/data/repositories/mock_study_repository.dart';
import 'package:owli/features/flashcards/data/services/local_ai_study_service.dart';
import 'package:owli/features/flashcards/presentation/screens/ai_study_screen.dart';
import 'package:owli/features/flashcards/presentation/screens/csv_flashcard_import_screen.dart';
import 'package:owli/features/flashcards/presentation/screens/study_calendar_screen.dart';
import 'package:owli/features/flashcards/presentation/screens/study_insights_screen.dart';
import 'package:owli/features/flashcards/presentation/screens/study_tools_screen.dart';
import 'package:owli/features/home/presentation/screens/global_search_screen.dart';
import 'package:owli/features/notes/data/notes_repository.dart';
import 'package:owli/features/notes/domain/models/note_item.dart';

class _FakeNotesRepository implements NotesRepository {
  _FakeNotesRepository({
    required this.notes,
    required this.subjects,
  });

  final List<NoteItem> notes;
  final List<SubjectItem> subjects;

  @override
  Future<List<NoteItem>> fetchNotes() async => notes;

  @override
  Future<List<SubjectItem>> fetchSubjects() async => subjects;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: child,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Cosmic Purple AI, Pomodoro, Search, and Account Screens', () {
    testWidgets('AiStudyScreen renders Cosmic Purple chrome and summarizes note', (
      WidgetTester tester,
    ) async {
      final NoteItem note = NoteItem(
        id: 'note-1',
        subjectId: 'subj-1',
        title: 'Quantum Mechanics',
        body:
            'Wave-particle duality describes how quantum objects exhibit both wave and particle properties. '
            'The Heisenberg uncertainty principle limits simultaneous measurement of position and momentum.',
        updatedAt: DateTime(2026, 12, 1),
      );

      await tester.pumpWidget(
        _wrap(
          AiStudyScreen(
            note: note,
            service: const LocalAiStudyService(simulatedDelay: Duration.zero),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CosmicBackground), findsOneWidget);
      expect(find.byType(OwliMascotBadge), findsOneWidget);
      expect(find.text('Quantum Mechanics'), findsOneWidget);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Quiz'), findsOneWidget);
      expect(find.text('Reviewer'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_study_summarize')));
      await tester.pumpAndSettle();

      expect(find.text('Key ideas'), findsOneWidget);
    });

    testWidgets('StudyToolsScreen renders Cosmic Pomodoro timer and goals', (
      WidgetTester tester,
    ) async {
      final MockStudyRepository repository = MockStudyRepository();

      await tester.pumpWidget(
        _wrap(StudyToolsScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CosmicBackground), findsOneWidget);
      expect(find.byType(OwliMascotBadge), findsOneWidget);
      expect(find.text('Study tools'), findsOneWidget);

      final Finder galaxyCard = find.byKey(
        const ValueKey('study_tools_galaxy_pomodoro_card'),
      );
      expect(galaxyCard, findsOneWidget);
      final Text titleText = tester.widget<Text>(find.text('Pomodoro focus'));
      expect(titleText.style?.color, Colors.white);

      await tester.scrollUntilVisible(
        find.text('25:00'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final Text timerDigits = tester.widget<Text>(find.text('25:00'));
      expect(timerDigits.style?.color, Colors.white);
      expect(find.text('Focus 25 min'), findsOneWidget);
      expect(find.text('Break 5 min'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Study streak'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(CosmicCard), findsWidgets);
    });

    testWidgets('StudyCalendarScreen renders Cosmic Purple calendar and schedule CTA', (
      WidgetTester tester,
    ) async {
      final MockStudyRepository repository = MockStudyRepository();

      await tester.pumpWidget(
        _wrap(StudyCalendarScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CosmicBackground), findsOneWidget);
      expect(find.byType(CosmicCard), findsWidgets);
      expect(find.text('Study calendar'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Schedule a study session'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Schedule a study session'), findsOneWidget);
    });

    testWidgets('StudyInsightsScreen renders Cosmic Purple insights cards', (
      WidgetTester tester,
    ) async {
      final MockStudyRepository repository = MockStudyRepository();

      await tester.pumpWidget(
        _wrap(StudyInsightsScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CosmicBackground), findsOneWidget);
      expect(find.byType(CosmicCard), findsWidgets);
      expect(find.text('Progress insights'), findsOneWidget);
      expect(find.text('Recent study activity'), findsOneWidget);
      expect(find.text('Progress by subject'), findsOneWidget);
    });

    testWidgets('CsvFlashcardImportScreen previews parsed cards in Cosmic cards', (
      WidgetTester tester,
    ) async {
      final MockStudyRepository repository = MockStudyRepository();

      await tester.pumpWidget(
        _wrap(
          CsvFlashcardImportScreen(
            repository: repository,
            subjectId: 'subj-1',
            csvText:
                'Front,Back\nMitochondria,Powerhouse of the cell\nDNA,Deoxyribonucleic acid',
            fileName: 'biology_cards.csv',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CosmicBackground), findsOneWidget);
      expect(find.byType(CosmicCard), findsWidgets);
      expect(find.text('Import CSV cards'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Mitochondria'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('Mitochondria'), findsOneWidget);
      expect(find.textContaining('Powerhouse of the cell'), findsOneWidget);
    });

    testWidgets('GlobalSearchScreen searches notes and decks in Cosmic Purple', (
      WidgetTester tester,
    ) async {
      final MockStudyRepository studyRepository = MockStudyRepository();
      final _FakeNotesRepository notesRepository = _FakeNotesRepository(
        subjects: const <SubjectItem>[
          SubjectItem(id: 'subj-1', name: 'Physics', colorIndex: 0),
        ],
        notes: <NoteItem>[
          NoteItem(
            id: 'note-1',
            subjectId: 'subj-1',
            title: 'Relativity Notes',
            body: 'Spacetime curvature and light cones.',
            updatedAt: DateTime(2026, 12, 1),
          ),
        ],
      );

      await tester.pumpWidget(
        _wrap(
          GlobalSearchScreen(
            notesRepository: notesRepository,
            studyRepository: studyRepository,
            onOpenNotes: () {},
            onOpenDecks: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CosmicBackground), findsOneWidget);
      expect(find.text('Search everything'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Relativity');
      await tester.pumpAndSettle();

      expect(find.text('Relativity Notes'), findsOneWidget);
      expect(find.textContaining('Note'), findsWidgets);
    });

    testWidgets(
      'EmailVerificationScreen renders Cosmic card with overlapping Owli mascot',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrap(const EmailVerificationScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(CosmicBackground), findsOneWidget);
        expect(find.byType(CosmicCard), findsOneWidget);
        expect(find.byType(OwliMascotBadge), findsOneWidget);
        expect(find.text('Almost there'), findsOneWidget);
        expect(find.text('Verify your email'), findsOneWidget);
        expect(find.text("I've verified my email"), findsOneWidget);
        expect(find.text('Resend verification link'), findsOneWidget);
        expect(find.text('Sign out'), findsOneWidget);
      },
    );

    testWidgets('AccountScreen opens Cosmic Accessibility Settings sheet', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AccountScreen(
            displayName: 'Nova Student',
            email: 'nova@owli.app',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder accessibilityBtn = find.byKey(
        const ValueKey('account_accessibility_button'),
      );
      await tester.ensureVisible(accessibilityBtn);
      await tester.tap(accessibilityBtn);
      await tester.pumpAndSettle();

      expect(find.text('Accessibility'), findsOneWidget);
      expect(find.text('High contrast'), findsOneWidget);
      expect(find.text('Reduce motion'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Accessibility'), findsNothing);
    });
  });
}
