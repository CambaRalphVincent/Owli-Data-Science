import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:owli/core/services/owli_sound_service.dart';
import 'package:owli/core/theme/app_theme.dart';
import 'package:owli/features/account/presentation/screens/account_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel soundChannel = MethodChannel(
    OwliSoundService.channelName,
  );
  final List<MethodCall> recordedCalls = <MethodCall>[];

  setUp(() {
    recordedCalls.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    OwliSoundService.instance.resetForTest();
    OwliSoundService.instance.allowChannelInTests = true;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(soundChannel, (MethodCall call) async {
          recordedCalls.add(call);
          if (call.method == 'isEnabled') {
            return true;
          }
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(soundChannel, null);
    OwliSoundService.instance.resetForTest();
  });

  group('OwliSoundService', () {
    test('dispatches expected native play calls for all 6 Cosmic cues', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final OwliSoundService service = OwliSoundService.instance;

      await service.playFlip();
      await service.playGotIt();
      await service.playDeckComplete();
      await service.playPomodoroDone();
      await service.playPop();
      await service.playHoot();

      expect(recordedCalls.length, 6);
      expect(
        recordedCalls.map((MethodCall c) => c.method).toList(),
        <String>['play', 'play', 'play', 'play', 'play', 'play'],
      );
      expect(
        recordedCalls
            .map((MethodCall c) => (c.arguments as Map<Object?, Object?>)['sound'])
            .toList(),
        <String>[
          'flip',
          'gotIt',
          'deckComplete',
          'pomodoroDone',
          'pop',
          'hoot',
        ],
      );
    });

    test('setEnabled persists state and suppresses play calls when disabled', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final OwliSoundService service = OwliSoundService.instance;

      await service.setEnabled(false);

      expect(service.enabled.value, isFalse);
      expect(recordedCalls.length, 1);
      expect(recordedCalls.single.method, 'setEnabled');
      expect(
        (recordedCalls.single.arguments as Map<Object?, Object?>)['enabled'],
        isFalse,
      );

      recordedCalls.clear();

      await service.playFlip();
      await service.playGotIt();
      await service.playDeckComplete();
      await service.playPomodoroDone();
      await service.playPop();
      await service.playHoot();

      expect(recordedCalls, isEmpty);

      // Reloading preference keeps sound effects disabled.
      service.enabled.value = true;
      await service.loadPreference();
      expect(service.enabled.value, isFalse);

      // Re-enabling restores native play calls.
      recordedCalls.clear();
      await service.setEnabled(true);
      await service.playHoot();

      expect(recordedCalls.map((MethodCall c) => c.method).toList(), <String>[
        'setEnabled',
        'play',
      ]);
      expect(
        (recordedCalls.last.arguments as Map<Object?, Object?>)['sound'],
        'hoot',
      );
    });

    testWidgets(
      'AccountScreen Sound Effects toggle updates preference and plays preview hoot when turned on',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const AccountScreen(showBackground: false),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sound Effects'), findsOneWidget);
        expect(
          find.text('Soft chimes & haptics (auto-mutes on silent)'),
          findsOneWidget,
        );

        final Finder switchFinder = find.byKey(
          const ValueKey('account_sound_effects_switch'),
        );
        expect(switchFinder, findsOneWidget);

        // Turn OFF: sends setEnabled(false) and does NOT play preview hoot.
        await tester.ensureVisible(switchFinder);
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(OwliSoundService.instance.enabled.value, isFalse);
        expect(recordedCalls.map((MethodCall c) => c.method).toList(), <String>[
          'setEnabled',
        ]);
        expect(
          (recordedCalls.single.arguments as Map<Object?, Object?>)['enabled'],
          isFalse,
        );

        recordedCalls.clear();

        // Turn ON: sends setEnabled(true) and plays preview hoot.
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(OwliSoundService.instance.enabled.value, isTrue);
        expect(recordedCalls.map((MethodCall c) => c.method).toList(), <String>[
          'setEnabled',
          'play',
        ]);
        expect(
          (recordedCalls.last.arguments as Map<Object?, Object?>)['sound'],
          'hoot',
        );
      },
    );
  });
}
