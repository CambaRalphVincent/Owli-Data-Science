import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/core/navigation/app_shell.dart';
import 'package:owli/core/theme/app_theme.dart';
import 'package:owli/core/widgets/owli_mascot_badge.dart';
import 'package:owli/features/notes/domain/models/note_item.dart';
import 'package:owli/features/notes/presentation/screens/notes_screen.dart';

Widget _wrapNotesScreen({
  List<SubjectItem>? initialSubjects,
  List<NoteItem>? initialNotes,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: NotesScreen(
      initialSubjects: initialSubjects,
      initialNotes: initialNotes,
    ),
  );
}

void main() {
  testWidgets('New Subject modal adds a subject chip with color tag', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrapNotesScreen());

    await tester.tap(find.byKey(const ValueKey('notes_add_subject_button')));
    await tester.pumpAndSettle();

    expect(find.text('New Subject'), findsOneWidget);
    expect(find.text('Give your notes a home.'), findsOneWidget);
    expect(find.text('Subject name'), findsOneWidget);
    expect(find.text('Pick a color'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Color tag 2'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Biology 101'),
      'Biology',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create Subject'));
    await tester.pumpAndSettle();

    expect(find.text('Biology'), findsOneWidget);
  });

  testWidgets('New Note screen creates and displays a note', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrapNotesScreen(initialNotes: const <NoteItem>[]));

    expect(find.text('No notes yet'), findsOneWidget);

    await tester.tap(find.text('+ New Note'));
    await tester.pumpAndSettle();

    expect(find.text('New Note'), findsOneWidget);
    expect(find.text('Catch a thought'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('note_subject_picker')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cosmic_subject_picker_menu')),
      findsOneWidget,
    );
    await tester.tap(find.text('Math').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter note title'),
      'Eigenvalues',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Start writing your note...'),
      'Scalar values associated with eigenvectors.',
    );

    final Finder saveButton = find.widgetWithText(FilledButton, 'Save Note');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Eigenvalues'), findsOneWidget);
    expect(
      find.text('Scalar values associated with eigenvectors.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Cosmic subject picker validates unselected state and highlights active subject',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrapNotesScreen(initialNotes: const <NoteItem>[]),
      );

      await tester.tap(find.text('+ New Note'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter note title'),
        'Unsorted Thought',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Start writing your note...'),
        'Needs a subject first.',
      );

      final Finder saveButton = find.widgetWithText(FilledButton, 'Save Note');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.text('Select a subject'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('note_subject_picker')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('cosmic_subject_picker_menu')),
        findsOneWidget,
      );

      await tester.tap(find.text('Math').last);
      await tester.pumpAndSettle();

      expect(find.text('Select a subject'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('note_subject_picker')),
          matching: find.text('Math'),
        ),
        findsOneWidget,
      );

      // Re-open menu and verify active subject displays a checkmark.
      await tester.tap(find.byKey(const ValueKey('note_subject_picker')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cosmic_subject_picker_menu')),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('NoteEditorScreen inline + Subject creates and selects subject', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrapNotesScreen());

    await tester.tap(find.text('+ New Note'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('editor_add_subject_button')));
    await tester.pumpAndSettle();

    expect(find.text('New Subject'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Biology 101'),
      'Physics',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create Subject'));
    await tester.pumpAndSettle();

    expect(find.text('Physics'), findsOneWidget);
  });

  testWidgets('Edit Note screen updates and deletes a note', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrapNotesScreen());

    await tester.tap(find.text('DFA Introduction'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Note'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter note title'),
      'DFA State Machines',
    );
    final Finder saveChangesButton = find.widgetWithText(
      FilledButton,
      'Save Changes',
    );
    await tester.ensureVisible(saveChangesButton);
    await tester.tap(saveChangesButton);
    await tester.pumpAndSettle();

    expect(find.text('DFA State Machines'), findsOneWidget);
    expect(find.text('DFA Introduction'), findsNothing);

    await tester.tap(find.text('DFA State Machines'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();

    expect(find.text('Delete note?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('DFA State Machines'), findsNothing);
  });

  testWidgets(
    'NotesScreen header and mascot stay unclipped below status bar in AppShell',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(412, 915),
              padding: EdgeInsets.only(top: 48, bottom: 24),
            ),
            child: AppShell(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Notes tab and verify title, mascot, and pills are below 48px status bar.
      await tester.tap(find.text('Notes').last);
      await tester.pumpAndSettle();

      final Rect titleRect = tester.getRect(find.text('Your Little\nLibrary'));
      final Rect mascotRect = tester.getRect(
        find
            .descendant(
              of: find.byType(NotesScreen),
              matching: find.byType(OwliMascotBadge),
            )
            .first,
      );
      final Rect keepItUpRect = tester.getRect(
        find
            .descendant(
              of: find.byType(NotesScreen),
              matching: find.text('Keep it up!'),
            )
            .first,
      );
      final Rect timeToStudyRect = tester.getRect(
        find
            .descendant(
              of: find.byType(NotesScreen),
              matching: find.text('Time to study'),
            )
            .first,
      );

      expect(titleRect.top, greaterThanOrEqualTo(48));
      expect(mascotRect.top, greaterThanOrEqualTo(48));
      expect(keepItUpRect.top, greaterThanOrEqualTo(48));
      expect(timeToStudyRect.top, greaterThanOrEqualTo(48));
    },
  );
}
