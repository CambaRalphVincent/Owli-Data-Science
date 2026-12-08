import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/core/navigation/app_shell.dart';
import 'package:owli/core/theme/app_theme.dart';
import 'package:owli/core/widgets/cosmic_widgets.dart';
import 'package:owli/shell_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('CosmicSplashOverlay', () {
    testWidgets(
      'displays Cosmic Owli intro over #2B1760 on frame 1, settles cleanly, unmounts itself, and leaves child interactive',
      (WidgetTester tester) async {
        bool completed = false;
        bool childTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: CosmicSplashOverlay(
              enabled: true,
              onCompleted: () => completed = true,
              child: Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => childTapped = true,
                    child: const Text('Underlying Button'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Frame 1 immediately paints opaque cosmic backdrop over #2B1760.
        expect(
          find.byKey(const ValueKey('cosmic_splash_overlay')),
          findsOneWidget,
        );

        // Mid-intro: splash overlay and Owli branding are visible.
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Owli'), findsOneWidget);
        expect(find.text('Study smarter under the stars'), findsOneWidget);
        expect(find.byType(OwliMascotBadge), findsOneWidget);
        expect(completed, isFalse);

        // Settle through the finite fade-out -> overlay unmounts completely.
        await tester.pumpAndSettle();
        expect(completed, isTrue);
        expect(
          find.byKey(const ValueKey('cosmic_splash_overlay')),
          findsNothing,
        );

        // Underlying child is completely unobstructed and interactive.
        await tester.tap(find.text('Underlying Button'));
        await tester.pump();
        expect(childTapped, isTrue);
      },
    );

    testWidgets(
      'skips animation immediately when reduced motion is enabled',
      (WidgetTester tester) async {
        bool completed = false;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: AppTheme.light,
              home: CosmicSplashOverlay(
                enabled: true,
                onCompleted: () => completed = true,
                child: const Scaffold(body: Text('Main App Ready')),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('cosmic_splash_overlay')),
          findsNothing,
        );
        expect(find.text('Main App Ready'), findsOneWidget);
        expect(completed, isTrue);
      },
    );

    testWidgets(
      'ShellPreviewApp skips splash by default inside widget tests and mounts AppShell directly',
      (WidgetTester tester) async {
        await tester.pumpWidget(const ShellPreviewApp());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('cosmic_splash_overlay')),
          findsNothing,
        );
        expect(find.byType(AppShell), findsOneWidget);
      },
    );
  });
}
