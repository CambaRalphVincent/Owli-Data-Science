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
  final List<MethodCall> recordedSoundCalls = <MethodCall>[];
  final List<MethodCall> recordedHapticCalls = <MethodCall>[];
  Map<String, Object> mockNativeSettings = <String, Object>{};

  Map<String, Object> defaultMockSettings() => <String, Object>{
    'masterEnabled': true,
    'hapticsEnabled': true,
    'volume': 0.85,
    'cardFlip': true,
    'mastery': true,
    'pomodoro': true,
    'mascot': true,
  };

  setUp(() {
    recordedSoundCalls.clear();
    recordedHapticCalls.clear();
    mockNativeSettings = defaultMockSettings();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    OwliSoundService.instance.resetForTest();
    OwliSoundService.instance.allowChannelInTests = true;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(soundChannel, (MethodCall call) async {
          recordedSoundCalls.add(call);
          if (call.method == 'getSettings') {
            return Map<String, Object>.from(mockNativeSettings);
          }
          if (call.method == 'updateSettings') {
            final Map<Object?, Object?> args =
                call.arguments as Map<Object?, Object?>;
            args.forEach((Object? key, Object? value) {
              if (key is String && value != null) {
                mockNativeSettings[key] = value;
              }
            });
            return true;
          }
          if (call.method == 'isEnabled') {
            return mockNativeSettings['masterEnabled'];
          }
          return true;
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          if (call.method == 'HapticFeedback.vibrate') {
            recordedHapticCalls.add(call);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(soundChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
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

      expect(recordedSoundCalls.length, 6);
      expect(
        recordedSoundCalls.map((MethodCall c) => c.method).toList(),
        <String>['play', 'play', 'play', 'play', 'play', 'play'],
      );
      expect(
        recordedSoundCalls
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

    test('gates each category independently and persists updates', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final OwliSoundService service = OwliSoundService.instance;

      // Disable Card Flip only.
      await service.setCardFlipEnabled(false);
      expect(service.cardFlipEnabled, isFalse);
      expect(service.summaryLabel, '3/4 active • 85%');

      recordedSoundCalls.clear();
      await service.playFlip();
      await service.playGotIt();
      expect(recordedSoundCalls.length, 1);
      expect(
        (recordedSoundCalls.single.arguments as Map<Object?, Object?>)['sound'],
        'gotIt',
      );

      // Disable Mastery (gates gotIt & deckComplete).
      await service.setMasteryEnabled(false);
      recordedSoundCalls.clear();
      await service.playGotIt();
      await service.playDeckComplete();
      await service.playPomodoroDone();
      expect(recordedSoundCalls.length, 1);
      expect(
        (recordedSoundCalls.single.arguments as Map<Object?, Object?>)['sound'],
        'pomodoroDone',
      );

      // Disable Pomodoro (gates pomodoroDone).
      await service.setPomodoroEnabled(false);
      recordedSoundCalls.clear();
      await service.playPomodoroDone();
      await service.playHoot();
      expect(recordedSoundCalls.length, 1);
      expect(
        (recordedSoundCalls.single.arguments as Map<Object?, Object?>)['sound'],
        'hoot',
      );

      // Disable Mascot (gates hoot & pop).
      await service.setMascotEnabled(false);
      expect(service.summaryLabel, '0/4 active • 85%');
      recordedSoundCalls.clear();
      await service.playHoot();
      await service.playPop();
      expect(recordedSoundCalls, isEmpty);

      // Reload from native restores all 4 disabled categories.
      await service.loadPreference();
      expect(service.cardFlipEnabled, isFalse);
      expect(service.masteryEnabled, isFalse);
      expect(service.pomodoroEnabled, isFalse);
      expect(service.mascotEnabled, isFalse);
    });

    test('gates haptics on hapticsEnabled independently of master audio', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final OwliSoundService service = OwliSoundService.instance;

      // Master audio OFF, haptics ON -> no play call, but haptics still fire.
      await service.setMasterEnabled(false);
      recordedSoundCalls.clear();
      recordedHapticCalls.clear();

      await service.playFlip();
      expect(recordedSoundCalls, isEmpty);
      expect(recordedHapticCalls.length, 1);

      // Haptics OFF -> suppresses haptic calls for both play and preview.
      await service.setHapticsEnabled(false);
      expect(service.hapticsEnabled, isFalse);
      recordedHapticCalls.clear();
      recordedSoundCalls.clear();

      await service.playGotIt();
      await service.previewSound(OwliSoundService.soundHoot);
      expect(recordedHapticCalls, isEmpty);
      expect(recordedSoundCalls.single.method, 'preview');
    });

    test('updates volume via updateSettings and suppresses play at 0.0', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final OwliSoundService service = OwliSoundService.instance;
      expect(service.volume, closeTo(0.85, 0.001));
      expect(service.volumePercent, 85);

      await service.setVolume(0.5);
      expect(service.volume, closeTo(0.5, 0.001));
      expect(service.summaryLabel, '4/4 active • 50%');
      expect(recordedSoundCalls.single.method, 'updateSettings');
      expect(
        (recordedSoundCalls.single.arguments as Map<Object?, Object?>)['volume'],
        closeTo(0.5, 0.001),
      );

      // Volume 0.0 suppresses normal play calls.
      await service.setVolume(0.0);
      recordedSoundCalls.clear();
      await service.playFlip();
      expect(recordedSoundCalls, isEmpty);

      // Clamping works for out-of-range values.
      await service.setVolume(1.8);
      expect(service.volume, 1.0);
      expect(service.volumePercent, 100);
    });

    test('previewSound dispatches preview even when category and master are muted', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final OwliSoundService service = OwliSoundService.instance;
      await service.setMasterEnabled(false);
      await service.setCardFlipEnabled(false);
      recordedSoundCalls.clear();
      recordedHapticCalls.clear();

      await service.previewSound(OwliSoundService.soundFlip);

      expect(recordedSoundCalls.length, 1);
      expect(recordedSoundCalls.single.method, 'preview');
      expect(
        (recordedSoundCalls.single.arguments as Map<Object?, Object?>)['sound'],
        'flip',
      );
      expect(recordedHapticCalls.length, 1);
    });

    testWidgets(
      'AccountScreen opens SoundHapticsSettingsSheet, toggles categories, previews sounds, and adjusts volume',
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

        expect(find.text('Sound & Haptics'), findsOneWidget);
        expect(find.text('4/4 active • 85%'), findsOneWidget);

        // Quick master switch on the Account card works inline.
        final Finder accountSwitch = find.byKey(
          const ValueKey('account_sound_effects_switch'),
        );
        await tester.ensureVisible(accountSwitch);
        await tester.tap(accountSwitch);
        await tester.pumpAndSettle();

        expect(OwliSoundService.instance.masterEnabled, isFalse);
        expect(find.text('Muted • Haptics on'), findsOneWidget);

        recordedSoundCalls.clear();
        await tester.tap(accountSwitch);
        await tester.pumpAndSettle();

        expect(OwliSoundService.instance.masterEnabled, isTrue);
        expect(
          recordedSoundCalls.map((MethodCall c) => c.method).toList(),
          <String>['updateSettings', 'play'],
        );
        expect(
          (recordedSoundCalls.last.arguments as Map<Object?, Object?>)['sound'],
          'hoot',
        );

        // Tap the Sound & Haptics card to open the Cosmic settings bottom sheet.
        await tester.tap(find.text('4/4 active • 85%'));
        await tester.pumpAndSettle();

        expect(find.text('Effects Volume'), findsOneWidget);
        expect(find.text('Card Flip & Swipe'), findsOneWidget);
        expect(find.text('Mastery & Deck Chimes'), findsOneWidget);
        expect(find.text('Pomodoro Timer Bell'), findsOneWidget);
        expect(find.text('Owli Hoot & Shield Nudges'), findsOneWidget);
        expect(
          find.text(
            'Automatically mutes when your phone is on Silent or Vibrate.',
          ),
          findsOneWidget,
        );

        // Tap primary & secondary preview buttons inside the sheet.
        recordedSoundCalls.clear();
        final Finder flipPreview = find.byKey(
          const ValueKey('sound_preview_flip'),
        );
        await tester.ensureVisible(flipPreview);
        await tester.tap(flipPreview);
        await tester.pump(const Duration(milliseconds: 300));

        final Finder gotItPreview = find.byKey(
          const ValueKey('sound_preview_gotIt'),
        );
        await tester.ensureVisible(gotItPreview);
        await tester.tap(gotItPreview);
        await tester.pump(const Duration(milliseconds: 300));

        final Finder deckPreview = find.byKey(
          const ValueKey('sound_preview_deckComplete'),
        );
        await tester.ensureVisible(deckPreview);
        await tester.tap(deckPreview);
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          recordedSoundCalls
              .where((MethodCall c) => c.method == 'preview')
              .map(
                (MethodCall c) =>
                    (c.arguments as Map<Object?, Object?>)['sound'],
              )
              .toList(),
          <String>['flip', 'gotIt', 'deckComplete'],
        );

        // Toggle Pomodoro category OFF inside the sheet.
        final Finder pomodoroSwitch = find.byKey(
          const ValueKey('sound_cat_pomodoro_switch'),
        );
        await tester.ensureVisible(pomodoroSwitch);
        await tester.tap(pomodoroSwitch);
        await tester.pumpAndSettle();
        expect(OwliSoundService.instance.pomodoroEnabled, isFalse);

        // Close sheet and verify Account summary reflects updated count.
        await tester.tap(find.byKey(const ValueKey('sound_sheet_close_button')));
        await tester.pumpAndSettle();
        expect(find.text('3/4 active • 85%'), findsOneWidget);
      },
    );
  });
}
