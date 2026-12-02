import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/core/navigation/app_shell.dart';
import 'package:owli/core/navigation/quick_actions_sheet.dart';
import 'package:owli/core/theme/app_colors.dart';
import 'package:owli/core/theme/app_spacing.dart';
import 'package:owli/core/theme/app_theme.dart';
import 'package:owli/core/widgets/cosmic_widgets.dart';
import 'package:owli/features/flashcards/presentation/screens/create_deck_screen.dart';
import 'package:owli/features/notes/presentation/screens/note_editor_screen.dart';
import 'package:owli/features/notes/presentation/widgets/new_subject_dialog.dart';

void main() {
  group('Cosmic Purple Theme', () {
    test('configures Cosmic palette, pill buttons, and rounded inputs', () {
      final ThemeData light = AppTheme.light;
      final ThemeData dark = AppTheme.dark;

      expect(light.colorScheme.brightness, Brightness.light);
      expect(dark.colorScheme.brightness, Brightness.dark);

      expect(light.colorScheme.primary, AppColors.primaryPurple);
      expect(light.colorScheme.surface, AppColors.cardSurface);
      expect(light.colorScheme.onSurface, AppColors.deepPlum);
      expect(light.colorScheme.onSurfaceVariant, AppColors.mutedPlum);
      expect(light.colorScheme.error, AppColors.destructiveRed);

      expect(light.inputDecorationTheme.filled, isTrue);
      expect(light.inputDecorationTheme.fillColor, AppColors.softLavender);

      final OutlineInputBorder inputBorder =
          light.inputDecorationTheme.border! as OutlineInputBorder;
      expect(
        inputBorder.borderRadius,
        BorderRadius.circular(AppSpacing.radiusInput),
      );

      final RoundedRectangleBorder cardShape =
          light.cardTheme.shape! as RoundedRectangleBorder;
      expect(
        cardShape.borderRadius,
        BorderRadius.circular(AppSpacing.radiusCard),
      );

      expect(
        light.elevatedButtonTheme.style?.shape?.resolve(<WidgetState>{}),
        isA<StadiumBorder>(),
      );
      expect(
        light.outlinedButtonTheme.style?.shape?.resolve(<WidgetState>{}),
        isA<StadiumBorder>(),
      );
    });
  });

  group('Reusable Cosmic Widgets', () {
    testWidgets('CosmicBackground allows taps to pass through to child', (
      WidgetTester tester,
    ) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CosmicBackground(
            child: Center(
              child: ElevatedButton(
                onPressed: () => tapped = true,
                child: const Text('Tap Me'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap Me'));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets(
      'OwliMascotBadge gracefully falls back when asset is absent',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  OwliMascotBadge.header(),
                  OwliMascotBadge.modal(),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OwliMascotBadge), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('CosmicCard renders straight surface and handles taps', (
      WidgetTester tester,
    ) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: CosmicCard(
              onTap: () => tapped = true,
              child: const Text('Cosmic Content'),
            ),
          ),
        ),
      );

      expect(find.text('Cosmic Content'), findsOneWidget);
      await tester.tap(find.text('Cosmic Content'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('FloatingTagPill clamps decorative tilt to +/- 3 degrees', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FloatingTagPill(
              label: 'Keep it up!',
              tiltDegrees: 15.0,
            ),
          ),
        ),
      );

      expect(find.text('Keep it up!'), findsOneWidget);

      final Transform transform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(FloatingTagPill),
          matching: find.byType(Transform),
        ),
      );
      final double expectedRadians = 3.0 * math.pi / 180.0;
      expect(
        transform.transform.entry(0, 0),
        closeTo(math.cos(expectedRadians), 1e-6),
      );
      expect(
        transform.transform.entry(1, 0),
        closeTo(math.sin(expectedRadians), 1e-6),
      );
    });
  });

  group('AppShell & QuickActionsSheet', () {
    testWidgets(
      'center + button opens QuickActionsSheet with only 3 MVP shortcuts',
      (WidgetTester tester) async {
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
        expect(
          find.descendant(
            of: find.byType(QuickActionsSheet),
            matching: find.byType(OwliMascotBadge),
          ),
          findsOneWidget,
        );
        expect(find.text('Quick Actions'), findsOneWidget);
        expect(find.text('Instant Shortcuts'), findsOneWidget);
        expect(find.byKey(const ValueKey('quick_actions_close_button')),
            findsOneWidget);

        expect(find.text('+ New Note'), findsOneWidget);
        expect(find.text('+ New Deck'), findsOneWidget);
        expect(find.text('+ New Subject'), findsOneWidget);

        // Ensure no AI flashcard generator UI is present.
        expect(find.textContaining('AI'), findsNothing);

        // Close via the X button.
        await tester.tap(
          find.byKey(const ValueKey('quick_actions_close_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(QuickActionsSheet), findsNothing);
      },
    );

    testWidgets('Quick Actions wires + New Subject to NewSubjectDialog', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AppShell(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_actions_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_action_new_subject')));
      await tester.pumpAndSettle();

      expect(find.byType(NewSubjectDialog), findsOneWidget);
    });

    testWidgets('Quick Actions wires + New Note to NoteEditorScreen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AppShell(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_actions_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_action_new_note')));
      await tester.pumpAndSettle();

      expect(find.byType(NoteEditorScreen), findsOneWidget);
    });

    testWidgets('Quick Actions wires + New Deck to CreateDeckScreen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AppShell(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_actions_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick_action_new_deck')));
      await tester.pumpAndSettle();

      expect(find.byType(CreateDeckScreen), findsOneWidget);
    });
  });
}
