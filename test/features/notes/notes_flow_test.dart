import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/core/navigation/app_shell.dart';
import 'package:owli/core/theme/app_colors.dart';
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
      find.widgetWithText(
        TextFormField,
        'Write your note. Select text, then choose a format.',
      ),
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
        find.widgetWithText(
          TextFormField,
          'Write your note. Select text, then choose a format.',
        ),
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

    expect(find.text('Save changes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save Changes').last);
    await tester.pumpAndSettle();

    expect(find.text('DFA State Machines'), findsOneWidget);
    expect(find.text('DFA Introduction'), findsNothing);

    await tester.tap(find.text('DFA State Machines'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Move note to Trash'));
    await tester.pumpAndSettle();

    expect(find.text('Move note to Trash?'), findsOneWidget);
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

  testWidgets(
    'NewSubjectDialog Owli mascot reacts to color swatch taps and typing',
    (WidgetTester tester) async {
      await tester.pumpWidget(_wrapNotesScreen());

      await tester.tap(find.byKey(const ValueKey('notes_add_subject_button')));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Owli mascot'), findsWidgets);

      final Finder auraFinder = find.byKey(
        const ValueKey('new_subject_owli_aura'),
      );
      final Finder scaleFinder = find.byKey(
        const ValueKey('new_subject_owli_scale'),
      );
      final Finder tiltFinder = find.byKey(
        const ValueKey('new_subject_owli_tilt'),
      );
      final Finder typingTiltFinder = find.byKey(
        const ValueKey('new_subject_owli_typing_tilt'),
      );

      expect(auraFinder, findsOneWidget);
      expect(tester.getSize(auraFinder), const Size(94, 94));

      Color auraShadowColor() {
        final AnimatedContainer aura = tester.widget<AnimatedContainer>(
          auraFinder,
        );
        final BoxDecoration decoration = aura.decoration! as BoxDecoration;
        return decoration.boxShadow!.first.color;
      }

      double currentScale() {
        final Transform transform = tester.widget<Transform>(scaleFinder);
        return transform.transform.storage[0];
      }

      double currentTiltRad() {
        final Transform transform = tester.widget<Transform>(tiltFinder);
        return math.atan2(
          transform.transform.storage[1],
          transform.transform.storage[0],
        );
      }

      // Initial state after entrance settles.
      expect(
        auraShadowColor(),
        AppColors.subjectTags[0].withValues(alpha: 0.34),
      );
      expect(currentScale(), closeTo(1.0, 0.001));
      expect(currentTiltRad(), closeTo(0.0, 0.001));
      expect(
        tester.widget<AnimatedRotation>(typingTiltFinder).turns,
        closeTo(0.0, 0.0001),
      );

      // Tap Color tag 2 (index 1, odd -> positive bounce tilt & new aura color).
      await tester.tap(find.bySemanticsLabel('Color tag 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));

      expect(
        auraShadowColor(),
        AppColors.subjectTags[1].withValues(alpha: 0.34),
      );
      expect(currentScale(), greaterThan(1.01));
      expect(currentTiltRad(), greaterThan(0.0));

      await tester.pumpAndSettle();
      expect(currentScale(), closeTo(1.0, 0.001));
      expect(currentTiltRad(), closeTo(0.0, 0.001));

      // Tap Color tag 3 (index 2, even -> negative bounce tilt & updated aura color).
      await tester.tap(find.bySemanticsLabel('Color tag 3'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));

      expect(
        auraShadowColor(),
        AppColors.subjectTags[2].withValues(alpha: 0.34),
      );
      expect(currentScale(), greaterThan(1.01));
      expect(currentTiltRad(), lessThan(0.0));

      await tester.pumpAndSettle();
      expect(currentScale(), closeTo(1.0, 0.001));
      expect(currentTiltRad(), closeTo(0.0, 0.001));

      // Typing a subject name tilts Owli slightly (+3.5°); clearing returns to 0°.
      final Finder nameField = find.widgetWithText(
        TextFormField,
        'e.g. Biology 101',
      );
      await tester.enterText(nameField, 'Astronomy');
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedRotation>(typingTiltFinder).turns,
        closeTo(3.5 / 360.0, 0.0001),
      );

      await tester.enterText(nameField, '');
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedRotation>(typingTiltFinder).turns,
        closeTo(0.0, 0.0001),
      );
    },
  );
}
