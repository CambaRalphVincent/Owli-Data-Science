import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight audio & haptics facade for Owli's Cosmic sound effects.
///
/// Delegates audio playback on Android to the native `com.example.owli/sound`
/// `MethodChannel` backed by `OwliSoundManager` (`SoundPool`), pairs each cue
/// with subtle [HapticFeedback], and safely no-ops in widget tests and
/// non-Android platforms.
class OwliSoundService {
  OwliSoundService._();

  static const String channelName = 'com.example.owli/sound';
  static const String _prefKeyEnabled = 'owli_sound_effects_enabled';

  static const String soundFlip = 'flip';
  static const String soundGotIt = 'gotIt';
  static const String soundDeckComplete = 'deckComplete';
  static const String soundPomodoroDone = 'pomodoroDone';
  static const String soundPop = 'pop';
  static const String soundHoot = 'hoot';

  static final OwliSoundService instance = OwliSoundService._();

  static const MethodChannel _channel = MethodChannel(channelName);

  /// Whether Owli's Cosmic sound effects and paired haptics are enabled.
  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  /// Allows unit/widget tests to opt in to real [MethodChannel] invocations
  /// when a `TestDefaultBinaryMessenger` mock handler is registered.
  @visibleForTesting
  bool allowChannelInTests = false;

  static bool get _isFlutterTestBinding {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains(
        'TestWidgetsFlutterBinding',
      );
    } catch (_) {
      return true;
    }
  }

  bool get _canUseNativeChannel =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      (allowChannelInTests || !_isFlutterTestBinding);

  /// Loads the user's sound effects preference from local storage (and syncs
  /// with native Android `SharedPreferences` when available).
  Future<void> loadPreference() async {
    bool resolved = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_prefKeyEnabled)) {
        resolved = prefs.getBool(_prefKeyEnabled) ?? true;
      } else if (_canUseNativeChannel) {
        final bool? nativeEnabled = await _channel.invokeMethod<bool>(
          'isEnabled',
        );
        if (nativeEnabled != null) {
          resolved = nativeEnabled;
          await prefs.setBool(_prefKeyEnabled, resolved);
        }
      }
    } catch (_) {
      // Keep default enabled state if storage or channel is unavailable.
    }

    enabled.value = resolved;

    if (_canUseNativeChannel) {
      try {
        await _channel.invokeMethod<bool>('setEnabled', <String, Object>{
          'enabled': resolved,
        });
      } catch (_) {
        // Safe no-op when native channel is unavailable.
      }
    }
  }

  /// Updates the user's sound effects preference and persists it to both
  /// Flutter [SharedPreferences] and native Android storage.
  Future<void> setEnabled(bool value) async {
    enabled.value = value;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKeyEnabled, value);
    } catch (_) {
      // Best-effort persistence.
    }

    if (_canUseNativeChannel) {
      try {
        await _channel.invokeMethod<bool>('setEnabled', <String, Object>{
          'enabled': value,
        });
      } catch (_) {
        // Safe no-op in tests or unsupported platforms.
      }
    }
  }

  /// Soft airy card flip swoosh + selection click haptic.
  Future<void> playFlip() => _play(
    soundFlip,
    haptic: HapticFeedback.selectionClick,
  );

  /// Warm ascending chime (C5 -> G5) + light impact haptic for "Got It".
  Future<void> playGotIt() => _play(
    soundGotIt,
    haptic: HapticFeedback.lightImpact,
  );

  /// Gentle Cosmic sparkle arpeggio + medium impact haptic on deck completion.
  Future<void> playDeckComplete() => _play(
    soundDeckComplete,
    haptic: HapticFeedback.mediumImpact,
  );

  /// Calm resonant bell chime + medium impact haptic on Pomodoro completion.
  Future<void> playPomodoroDone() => _play(
    soundPomodoroDone,
    haptic: HapticFeedback.mediumImpact,
  );

  /// Soft warm bubble pop + selection click haptic for capture & nudges.
  Future<void> playPop() => _play(
    soundPop,
    haptic: HapticFeedback.selectionClick,
  );

  /// Warm two-note Owli hoot + selection click haptic for mascot interactions.
  Future<void> playHoot() => _play(
    soundHoot,
    haptic: HapticFeedback.selectionClick,
  );

  Future<void> _play(
    String soundKey, {
    required Future<void> Function() haptic,
  }) async {
    if (!enabled.value) return;

    if (!_isFlutterTestBinding) {
      try {
        unawaited(haptic());
      } catch (_) {
        // Ignore haptic errors on devices without vibrators.
      }
    }

    if (!_canUseNativeChannel) return;

    try {
      await _channel.invokeMethod<bool>('play', <String, Object>{
        'sound': soundKey,
      });
    } catch (_) {
      // Safe no-op in widget tests or non-Android platforms.
    }
  }

  /// Resets in-memory state between unit/widget tests.
  @visibleForTesting
  void resetForTest() {
    enabled.value = true;
    allowChannelInTests = false;
  }
}
