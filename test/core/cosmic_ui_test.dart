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
      'center + button opens QuickActionsSheet with Instant Shortcuts and Owli AI controls',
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
        expect(find.text('Quick Actions & Owli AI'), findsOneWidget);
        expect(find.text('Instant Shortcuts'), findsOneWidget);
        expect(find.byKey(const ValueKey('quick_actions_close_button')),
            findsOneWidget);

        expect(find.text('+ New Note'), findsOneWidget);
        expect(find.text('+ New Deck'), findsOneWidget);
        expect(find.text('+ New Subject'), findsOneWidget);

        // Owli AI note-to-flashcard controls are present below the shortcuts.
        expect(find.text('Owli AI · Generate from Note'), findsOneWidget);
        expect(find.byKey(const ValueKey('ai_note_selector')), findsOneWidget);
        expect(find.text('Select a saved note...'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ai_generate_flashcards_button')),
          findsOneWidget,
        );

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

    testWidgets(
      'center + button rotates 45 degrees while QuickActionsSheet is open',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const AppShell(),
          ),
        );
        await tester.pumpAndSettle();

        AnimatedRotation iconRotation() => tester.widget<AnimatedRotation>(
          find.byKey(const ValueKey('quick_actions_icon_rotation')),
        );

        expect(iconRotation().turns, 0.0);

        await tester.tap(find.byKey(const ValueKey('quick_actions_button')));
        await tester.pumpAndSettle();

        expect(iconRotation().turns, 0.125);

        await tester.tap(
          find.byKey(const ValueKey('quick_actions_close_button')),
        );
        await tester.pumpAndSettle();

        expect(iconRotation().turns, 0.0);
      },
    );

    testWidgets(
      'QuickActionsSheet Owli mascot pops in, renders cosmic aura, reacts to each shortcut tile, and settles',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: Center(child: QuickActionsSheet()),
            ),
          ),
        );
        // Pump mid-entrance (during delayed 650ms pop + bounce + wiggle).
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const ValueKey('quick_actions_cosmic_aura')),
          findsOneWidget,
        );

        // Settles finite 140ms + 650ms entrance cleanly with zero timeout.
        await tester.pumpAndSettle();

        AnimatedRotation mascotRotation() => tester.widget<AnimatedRotation>(
          find.byKey(const ValueKey('quick_actions_mascot_rotation')),
        );
        AnimatedScale mascotScale() => tester.widget<AnimatedScale>(
          find.byKey(const ValueKey('quick_actions_mascot_scale')),
        );

        expect(mascotRotation().turns, 0.0);
        expect(mascotScale().scale, 1.0);

        // Hold left tile (+ New Note) -> tilt -8 degrees + 1.10x scale.
        final TestGesture leftGesture = await tester.startGesture(
          tester.getCenter(
            find.byKey(const ValueKey('quick_action_new_note')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 180));
        expect(mascotRotation().turns, closeTo(-8.0 / 360.0, 1e-6));
        expect(mascotScale().scale, closeTo(1.10, 1e-6));
        await leftGesture.cancel();
        await tester.pumpAndSettle();
        expect(mascotRotation().turns, 0.0);
        expect(mascotScale().scale, 1.0);

        // Hold center tile (+ New Deck) -> 0 degrees + 1.10x scale.
        final TestGesture centerGesture = await tester.startGesture(
          tester.getCenter(
            find.byKey(const ValueKey('quick_action_new_deck')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 180));
        expect(mascotRotation().turns, 0.0);
        expect(mascotScale().scale, closeTo(1.10, 1e-6));
        await centerGesture.cancel();
        await tester.pumpAndSettle();
        expect(mascotScale().scale, 1.0);

        // Hold right tile (+ New Subject) -> tilt +8 degrees + 1.10x scale.
        final TestGesture rightGesture = await tester.startGesture(
          tester.getCenter(
            find.byKey(const ValueKey('quick_action_new_subject')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 180));
        expect(mascotRotation().turns, closeTo(8.0 / 360.0, 1e-6));
        expect(mascotScale().scale, closeTo(1.10, 1e-6));
        await rightGesture.cancel();
        await tester.pumpAndSettle();
        expect(mascotRotation().turns, 0.0);
        expect(mascotScale().scale, 1.0);
      },
    );

    testWidgets(
      'QuickActionsSheet ambient cosmic aura and sparkles advance cleanly when enabled',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: Center(
                child: QuickActionsSheet(enableAmbientMotion: true),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 900));
        expect(
          find.byKey(const ValueKey('quick_actions_cosmic_aura')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppShell shares one persistent CosmicBackground with horizontal parallax and staggered card depth',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const AppShell(),
          ),
        );
        await tester.pumpAndSettle();

        final Scaffold shellScaffold = tester.widget<Scaffold>(
          find
              .descendant(
                of: find.byType(AppShell),
                matching: find.byType(Scaffold),
              )
              .first,
        );
        expect(shellScaffold.backgroundColor, AppColors.cosmicGradientBottom);

        // Exactly one shared CosmicBackground sits behind all 4 mounted tabs.
        expect(find.byType(CosmicBackground), findsOneWidget);
        CosmicBackground sharedSky() => tester.widget<CosmicBackground>(
          find.byKey(const ValueKey<String>('app_shell_shared_sky')),
        );
        expect(sharedSky().horizontalParallax, 0.0);

        expect(find.text('Continue Studying'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);

        await tester.tap(find.text('Notes').last);
        // Pump start frame, then advance 160ms into the 320ms transition.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 160));
        expect(tester.takeException(), isNull);

        // Shared sky drifts horizontally toward -18.0 for tab index 1.
        expect(sharedSky().horizontalParallax, lessThan(0.0));
        expect(sharedSky().horizontalParallax, greaterThan(-18.0));

        // Verify incoming Notes tab slides from right at full 1.0 opacity
        // and settles in scale while outgoing Home tab recedes left, scales
        // down, and fades cleanly over the shared sky.
        final FractionalTranslation incomingSlide =
            tester.widget<FractionalTranslation>(
          find.byKey(const ValueKey<String>('tab_slide_1')),
        );
        final Transform incomingScale = tester.widget<Transform>(
          find.byKey(const ValueKey<String>('tab_scale_1')),
        );
        final Opacity incomingOpacity = tester.widget<Opacity>(
          find.byKey(const ValueKey<String>('tab_opacity_1')),
        );
        final FractionalTranslation outgoingSlide =
            tester.widget<FractionalTranslation>(
          find.byKey(const ValueKey<String>('tab_slide_0')),
        );
        final Transform outgoingScale = tester.widget<Transform>(
          find.byKey(const ValueKey<String>('tab_scale_0')),
        );
        final Opacity outgoingOpacity = tester.widget<Opacity>(
          find.byKey(const ValueKey<String>('tab_opacity_0')),
        );
        expect(incomingSlide.translation.dx, greaterThan(0.0));
        expect(incomingSlide.translation.dx, lessThan(1.0));
        expect(incomingScale.transform.entry(0, 0), greaterThan(0.96));
        expect(incomingScale.transform.entry(0, 0), lessThan(1.0));
        expect(incomingOpacity.opacity, 1.0);
        expect(outgoingSlide.translation.dx, lessThan(0.0));
        expect(outgoingScale.transform.entry(0, 0), lessThan(1.0));
        expect(outgoingScale.transform.entry(0, 0), greaterThanOrEqualTo(0.93));
        expect(outgoingOpacity.opacity, lessThan(1.0));

        // Incoming Notes cards receive staggered horizontal follow-through
        // depth via CosmicTabTransitionScope (index 1 lags > index 0).
        final Transform noteCard0Transform = tester.widget<Transform>(
          find
              .descendant(
                of: find.byKey(const ValueKey<String>('note_entrance_note-1')),
                matching: find.byType(Transform),
              )
              .first,
        );
        final Transform noteCard1Transform = tester.widget<Transform>(
          find
              .descendant(
                of: find.byKey(const ValueKey<String>('note_entrance_note-2')),
                matching: find.byType(Transform),
              )
              .first,
        );
        expect(noteCard0Transform.transform.getTranslation().x, 0.0);
        expect(
          noteCard1Transform.transform.getTranslation().x,
          greaterThan(0.0),
        );

        await tester.pumpAndSettle();
        expect(sharedSky().horizontalParallax, -18.0);
        expect(find.text('Your Little\nLibrary'), findsOneWidget);

        // Return to Home and verify mastery ring + CosmicEntrance stay settled
        // immediately on the very first frame (no reset back to 0% or 0 opacity).
        await tester.tap(find.text('Home').last);
        await tester.pump();
        expect(find.text('0%'), findsOneWidget);

        final Opacity homeHeroEntranceOpacity = tester.widget<Opacity>(
          find
              .descendant(
                of: find.byType(CosmicEntrance).first,
                matching: find.byType(Opacity),
              )
              .first,
        );
        expect(homeHeroEntranceOpacity.opacity, 1.0);

        await tester.pump(const Duration(milliseconds: 160));
        expect(find.text('0%'), findsOneWidget);
        await tester.pumpAndSettle();
        expect(sharedSky().horizontalParallax, 0.0);
        expect(find.text('Continue Studying'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Cosmic Purple Micro-Animations', () {
    testWidgets(
      'ambient motion defaults off in Flutter tests so pumpAndSettle settles',
      (WidgetTester tester) async {
        expect(isRunningInFlutterTest, isTrue);

        await tester.pumpWidget(
          const MaterialApp(
            home: CosmicBackground(
              child: Center(child: OwliMascotBadge.header()),
            ),
          ),
        );

        // Must settle immediately with zero timeout.
        await tester.pumpAndSettle();

        expect(find.byType(CosmicBackground), findsOneWidget);
        expect(find.byType(OwliMascotBadge), findsOneWidget);
      },
    );

    testWidgets(
      'CosmicEntrance and CosmicModalEntrance animate to full opacity and settle',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  CosmicEntrance(index: 0, child: Text('Card 1')),
                  CosmicEntrance(index: 7, child: Text('Card Capped')),
                  CosmicModalEntrance(child: Text('Modal Card')),
                ],
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Card 1'), findsOneWidget);
        expect(find.text('Card Capped'), findsOneWidget);
        expect(find.text('Modal Card'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('CosmicCard applies press-down scale while pointer is held', (
      WidgetTester tester,
    ) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: CosmicCard(
                onTap: () => tapped = true,
                child: const Text('Press Me'),
              ),
            ),
          ),
        ),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.text('Press Me')),
      );
      await tester.pump(const Duration(milliseconds: 120));

      final AnimatedScale pressedScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byType(CosmicCard),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(pressedScale.scale, 0.97);

      await gesture.up();
      await tester.pumpAndSettle();

      final AnimatedScale releasedScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byType(CosmicCard),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(releasedScale.scale, 1.0);
      expect(tapped, isTrue);
    });

    testWidgets(
      'CosmicCard shimmer sweep and CosmicBackground scrollOffset settle cleanly',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CosmicBackground(
              scrollOffset: 120.0,
              child: Scaffold(
                backgroundColor: Colors.transparent,
                body: Center(
                  child: CosmicCard(
                    enableShimmer: true,
                    child: Text('Shimmer Hero'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Mid-sweep frame paints without errors.
        await tester.pump(const Duration(milliseconds: 550));
        expect(find.text('Shimmer Hero'), findsOneWidget);

        // Settles cleanly after finite 1100ms sweep.
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CosmicBackground comets and OwliMascotBadge orbits advance when explicitly enabled',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CosmicBackground(
              enableAmbientMotion: true,
              child: Center(
                child: OwliMascotBadge.header(enableAmbientMotion: true),
              ),
            ),
          ),
        );

        // Pump through comet window (~18% of 10.8s cycle) and orbit rotation.
        await tester.pump(const Duration(milliseconds: 1900));
        expect(find.byType(CosmicBackground), findsOneWidget);
        expect(find.byType(OwliMascotBadge), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'OwliMascotBadge.header preserves float phase without snapping when TickerMode toggles',
      (WidgetTester tester) async {
        final double phase = cosmicAmbientPhase(
          const Duration(milliseconds: 2800),
        );
        expect(phase, greaterThanOrEqualTo(0.0));
        expect(phase, lessThan(1.0));

        Widget buildHarness({required bool enabled}) {
          return MaterialApp(
            home: TickerMode(
              enabled: enabled,
              child: const CosmicBackground(
                enableAmbientMotion: true,
                child: Center(
                  child: OwliMascotBadge.header(enableAmbientMotion: true),
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildHarness(enabled: true));
        // Advance ~700ms (quarter of 2800ms cycle) so vertical offset is non-zero.
        await tester.pump(const Duration(milliseconds: 700));

        double currentFloatDy() {
          final Transform floatTransform = tester.widget<Transform>(
            find
                .descendant(
                  of: find.byType(OwliMascotBadge),
                  matching: find.byType(Transform),
                )
                .first,
          );
          return floatTransform.transform.getTranslation().y;
        }

        final double dyBeforePause = currentFloatDy();

        // Pausing TickerMode must hold the current vertical float position (no snap to 0).
        await tester.pumpWidget(buildHarness(enabled: false));
        await tester.pump();
        expect(currentFloatDy(), closeTo(dyBeforePause, 1e-6));

        // Resuming TickerMode continues cleanly without throwing.
        await tester.pumpWidget(buildHarness(enabled: true));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Cosmic Purple SnackBar', () {
    test('AppTheme configures floating Cosmic SnackBarThemeData', () {
      for (final ThemeData theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
        final SnackBarThemeData snackBar = theme.snackBarTheme;
        expect(snackBar.behavior, SnackBarBehavior.floating);
        expect(snackBar.backgroundColor, AppColors.cardSurface);
        expect(snackBar.elevation, 8);
        expect(
          snackBar.insetPadding,
          const EdgeInsets.fromLTRB(20, 0, 20, 24),
        );
        expect(snackBar.contentTextStyle?.color, AppColors.deepPlum);
        expect(snackBar.contentTextStyle?.fontSize, 14);
        expect(snackBar.contentTextStyle?.fontWeight, FontWeight.w700);

        final RoundedRectangleBorder shape =
            snackBar.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(20));
        expect(shape.side.color, AppColors.lavenderBorder);
        expect(shape.side.width, 1.4);
      }
    });

    testWidgets(
      'showCosmicSnackBar renders success and error badges and clears active banners',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) {
                  return Column(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => showCosmicSnackBar(
                          context,
                          'Flashcard added successfully!',
                        ),
                        child: const Text('Success'),
                      ),
                      ElevatedButton(
                        onPressed: () => showCosmicSnackBar(
                          context,
                          'Connection failed.',
                          isError: true,
                        ),
                        child: const Text('Error'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Success'));
        await tester.pumpAndSettle();

        expect(find.text('Flashcard added successfully!'), findsOneWidget);
        final Icon successIcon = tester.widget<Icon>(
          find.byIcon(Icons.check_rounded),
        );
        expect(successIcon.color, AppColors.positiveMint);

        final SnackBar successBar = tester.widget<SnackBar>(
          find.byType(SnackBar),
        );
        expect(successBar.behavior, SnackBarBehavior.floating);
        expect(successBar.backgroundColor, AppColors.cardSurface);

        // Trigger error snackbar while success is still shown; previous banner clears.
        await tester.tap(find.text('Error'));
        await tester.pumpAndSettle();

        expect(find.text('Flashcard added successfully!'), findsNothing);
        expect(find.text('Connection failed.'), findsOneWidget);
        final Icon errorIcon = tester.widget<Icon>(
          find.byIcon(Icons.error_outline_rounded),
        );
        expect(errorIcon.color, AppColors.destructiveRed);
      },
    );
  });

  group('Cosmic Purple Dialogs & Popup Menus', () {
    test('AppTheme configures Cosmic PopupMenuThemeData', () {
      for (final ThemeData theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
        final PopupMenuThemeData menuTheme = theme.popupMenuTheme;
        expect(menuTheme.color, AppColors.cardSurface);
        expect(menuTheme.elevation, 8);

        final RoundedRectangleBorder shape =
            menuTheme.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(20));
        expect(shape.side.color, AppColors.lavenderBorder);
        expect(shape.side.width, 1.4);
      }
    });

    testWidgets(
      'showCosmicConfirmDialog returns true on confirm and false on cancel',
      (WidgetTester tester) async {
        bool? lastResult;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) {
                  return ElevatedButton(
                    onPressed: () async {
                      lastResult = await showCosmicConfirmDialog(
                        context,
                        title: 'Delete note?',
                        message: 'This note will be permanently removed.',
                      );
                    },
                    child: const Text('Open Confirm'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Confirm'));
        await tester.pumpAndSettle();

        expect(find.byType(CosmicModalEntrance), findsOneWidget);
        expect(find.text('Delete note?'), findsOneWidget);
        expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(lastResult, isFalse);

        await tester.tap(find.text('Open Confirm'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(lastResult, isTrue);
      },
    );

    testWidgets(
      'showCosmicBatchDialog selects batch index via study_batch_* keys and supports Cancel',
      (WidgetTester tester) async {
        int? selectedBatch;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) {
                  return ElevatedButton(
                    onPressed: () async {
                      selectedBatch = await showCosmicBatchDialog(
                        context,
                        title: 'Choose a study batch',
                        batchLabels: const <String>[
                          'Batch 1: Cards 1–10',
                          'Batch 2: Cards 11–14',
                        ],
                      );
                    },
                    child: const Text('Open Batch'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Batch'));
        await tester.pumpAndSettle();

        expect(find.text('Choose a study batch'), findsOneWidget);
        expect(find.byKey(const ValueKey('study_batch_0')), findsOneWidget);
        expect(find.byKey(const ValueKey('study_batch_1')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('study_batch_1')));
        await tester.pumpAndSettle();
        expect(selectedBatch, 1);

        await tester.tap(find.text('Open Batch'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(selectedBatch, isNull);
      },
    );

    testWidgets(
      'CosmicIconBadge renders across all tones and custom accentColor and settles cleanly',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: Center(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    CosmicIconBadge(
                      icon: Icons.style_rounded,
                      tone: CosmicBadgeTone.violet,
                    ),
                    CosmicIconBadge(
                      icon: Icons.timer_rounded,
                      tone: CosmicBadgeTone.amber,
                    ),
                    CosmicIconBadge(
                      icon: Icons.insights_rounded,
                      tone: CosmicBadgeTone.aqua,
                    ),
                    CosmicIconBadge(
                      icon: Icons.auto_awesome_rounded,
                      tone: CosmicBadgeTone.rose,
                    ),
                    CosmicIconBadge(
                      icon: Icons.calendar_month_rounded,
                      tone: CosmicBadgeTone.emerald,
                    ),
                    CosmicIconBadge(
                      icon: Icons.description_outlined,
                      accentColor: Color(0xFF3B82F6),
                      size: 44,
                      iconSize: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CosmicIconBadge), findsNWidgets(6));
        expect(find.byIcon(Icons.style_rounded), findsOneWidget);
        expect(find.byIcon(Icons.timer_rounded), findsOneWidget);
        expect(find.byIcon(Icons.insights_rounded), findsOneWidget);
        expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
        expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);
        expect(find.byIcon(Icons.description_outlined), findsOneWidget);
      },
    );
  });
}
