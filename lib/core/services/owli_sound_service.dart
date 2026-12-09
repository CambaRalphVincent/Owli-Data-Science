import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight audio & haptics facade for Owli's Cosmic sound effects.
///
/// Delegates audio playback and persistence on Android to the native
/// `com.example.owli/sound` `MethodChannel` backed by `OwliSoundManager`
/// (`SoundPool`), gates haptics on [hapticsEnabled], gates playback on
/// [masterEnabled] plus per-category toggles, and safely no-ops in widget tests
/// and non-Android platforms.
class OwliSoundService extends ChangeNotifier {
  OwliSoundService._();

  static const String channelName = 'com.example.owli/sound';

  static const String _prefKeyMasterEnabled = 'owli_sound_effects_enabled';
  static const String _prefKeyHapticsEnabled = 'owli_haptics_enabled';
  static const String _prefKeyVolume = 'owli_sound_volume';
  static const String _prefKeyCardFlip = 'owli_sfx_cat_card_flip';
  static const String _prefKeyMastery = 'owli_sfx_cat_mastery';
  static const String _prefKeyPomodoro = 'owli_sfx_cat_pomodoro';
  static const String _prefKeyMascot = 'owli_sfx_cat_mascot';

  static const double defaultVolume = 0.85;

  static const String soundFlip = 'flip';
  static const String soundGotIt = 'gotIt';
  static const String soundDeckComplete = 'deckComplete';
  static const String soundPomodoroDone = 'pomodoroDone';
  static const String soundPop = 'pop';
  static const String soundHoot = 'hoot';

  static final OwliSoundService instance = OwliSoundService._();

  static const MethodChannel _channel = MethodChannel(channelName);

  /// Backward-compatible [ValueNotifier] mirroring [masterEnabled].
  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  bool _masterEnabled = true;
  bool _hapticsEnabled = true;
  double _volume = defaultVolume;
  bool _cardFlipEnabled = true;
  bool _masteryEnabled = true;
  bool _pomodoroEnabled = true;
  bool _mascotEnabled = true;

  bool get masterEnabled => _masterEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  double get volume => _volume;
  bool get cardFlipEnabled => _cardFlipEnabled;
  bool get masteryEnabled => _masteryEnabled;
  bool get pomodoroEnabled => _pomodoroEnabled;
  bool get mascotEnabled => _mascotEnabled;

  /// Number of enabled sound categories (0..4).
  int get activeCategoryCount {
    int count = 0;
    if (_cardFlipEnabled) count++;
    if (_masteryEnabled) count++;
    if (_pomodoroEnabled) count++;
    if (_mascotEnabled) count++;
    return count;
  }

  /// Rounded percentage representation of [volume] (`0`..`100`).
  int get volumePercent => (_volume * 100).round().clamp(0, 100);

  /// Concise summary shown on the Account / Settings row.
  String get summaryLabel {
    if (!_masterEnabled) {
      return _hapticsEnabled ? 'Muted • Haptics on' : 'Muted';
    }
    return '$activeCategoryCount/4 active • $volumePercent%';
  }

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

  /// Loads all Sound & Haptics settings from native Android storage (when
  /// available) or Flutter [SharedPreferences].
  Future<void> loadPreference() async {
    bool loadedFromNative = false;

    if (_canUseNativeChannel) {
      try {
        final Map<Object?, Object?>? raw = await _channel
            .invokeMapMethod<Object?, Object?>('getSettings');
        if (raw != null && raw.isNotEmpty) {
          _masterEnabled = (raw['masterEnabled'] as bool?) ?? true;
          _hapticsEnabled = (raw['hapticsEnabled'] as bool?) ?? true;
          final Object? rawVol = raw['volume'];
          if (rawVol is num) {
            _volume = rawVol.toDouble().clamp(0.0, 1.0);
          } else {
            _volume = defaultVolume;
          }
          _cardFlipEnabled = (raw['cardFlip'] as bool?) ?? true;
          _masteryEnabled = (raw['mastery'] as bool?) ?? true;
          _pomodoroEnabled = (raw['pomodoro'] as bool?) ?? true;
          _mascotEnabled = (raw['mascot'] as bool?) ?? true;
          loadedFromNative = true;
          await _persistAllToSharedPreferences();
        }
      } catch (_) {
        // Fall through to SharedPreferences.
      }
    }

    if (!loadedFromNative) {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        _masterEnabled = prefs.getBool(_prefKeyMasterEnabled) ?? true;
        _hapticsEnabled = prefs.getBool(_prefKeyHapticsEnabled) ?? true;
        _volume = (prefs.getDouble(_prefKeyVolume) ?? defaultVolume).clamp(
          0.0,
          1.0,
        );
        _cardFlipEnabled = prefs.getBool(_prefKeyCardFlip) ?? true;
        _masteryEnabled = prefs.getBool(_prefKeyMastery) ?? true;
        _pomodoroEnabled = prefs.getBool(_prefKeyPomodoro) ?? true;
        _mascotEnabled = prefs.getBool(_prefKeyMascot) ?? true;
      } catch (_) {
        // Keep current defaults if storage is unavailable.
      }

      if (_canUseNativeChannel) {
        await _sendUpdateSettingsToNative(<String, Object>{
          'masterEnabled': _masterEnabled,
          'hapticsEnabled': _hapticsEnabled,
          'volume': _volume,
          'cardFlip': _cardFlipEnabled,
          'mastery': _masteryEnabled,
          'pomodoro': _pomodoroEnabled,
          'mascot': _mascotEnabled,
        });
      }
    }

    enabled.value = _masterEnabled;
    notifyListeners();
  }

  /// Convenience alias for [setMasterEnabled].
  Future<void> setEnabled(bool value) => setMasterEnabled(value);

  Future<void> setMasterEnabled(bool value) =>
      updateSettings(masterEnabled: value);

  Future<void> setHapticsEnabled(bool value) =>
      updateSettings(hapticsEnabled: value);

  Future<void> setVolume(double value) =>
      updateSettings(volume: value.clamp(0.0, 1.0));

  Future<void> setCardFlipEnabled(bool value) =>
      updateSettings(cardFlipEnabled: value);

  Future<void> setMasteryEnabled(bool value) =>
      updateSettings(masteryEnabled: value);

  Future<void> setPomodoroEnabled(bool value) =>
      updateSettings(pomodoroEnabled: value);

  Future<void> setMascotEnabled(bool value) =>
      updateSettings(mascotEnabled: value);

  /// Updates one or more Sound & Haptics settings, notifies listeners
  /// immediately, and persists to both Flutter [SharedPreferences] and the
  /// native Android `com.example.owli/sound` channel.
  Future<void> updateSettings({
    bool? masterEnabled,
    bool? hapticsEnabled,
    double? volume,
    bool? cardFlipEnabled,
    bool? masteryEnabled,
    bool? pomodoroEnabled,
    bool? mascotEnabled,
  }) async {
    final Map<String, Object> nativePayload = <String, Object>{};

    if (masterEnabled != null) {
      _masterEnabled = masterEnabled;
      enabled.value = masterEnabled;
      nativePayload['masterEnabled'] = masterEnabled;
    }
    if (hapticsEnabled != null) {
      _hapticsEnabled = hapticsEnabled;
      nativePayload['hapticsEnabled'] = hapticsEnabled;
    }
    if (volume != null) {
      final double clamped = volume.clamp(0.0, 1.0);
      _volume = clamped;
      nativePayload['volume'] = clamped;
    }
    if (cardFlipEnabled != null) {
      _cardFlipEnabled = cardFlipEnabled;
      nativePayload['cardFlip'] = cardFlipEnabled;
    }
    if (masteryEnabled != null) {
      _masteryEnabled = masteryEnabled;
      nativePayload['mastery'] = masteryEnabled;
    }
    if (pomodoroEnabled != null) {
      _pomodoroEnabled = pomodoroEnabled;
      nativePayload['pomodoro'] = pomodoroEnabled;
    }
    if (mascotEnabled != null) {
      _mascotEnabled = mascotEnabled;
      nativePayload['mascot'] = mascotEnabled;
    }

    if (nativePayload.isEmpty) return;

    notifyListeners();

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (masterEnabled != null) {
        await prefs.setBool(_prefKeyMasterEnabled, _masterEnabled);
      }
      if (hapticsEnabled != null) {
        await prefs.setBool(_prefKeyHapticsEnabled, _hapticsEnabled);
      }
      if (volume != null) {
        await prefs.setDouble(_prefKeyVolume, _volume);
      }
      if (cardFlipEnabled != null) {
        await prefs.setBool(_prefKeyCardFlip, _cardFlipEnabled);
      }
      if (masteryEnabled != null) {
        await prefs.setBool(_prefKeyMastery, _masteryEnabled);
      }
      if (pomodoroEnabled != null) {
        await prefs.setBool(_prefKeyPomodoro, _pomodoroEnabled);
      }
      if (mascotEnabled != null) {
        await prefs.setBool(_prefKeyMascot, _mascotEnabled);
      }
    } catch (_) {
      // Best-effort persistence.
    }

    if (_canUseNativeChannel) {
      await _sendUpdateSettingsToNative(nativePayload);
    }
  }

  /// Soft airy card flip swoosh + selection click haptic.
  Future<void> playFlip() => _play(
    soundFlip,
    categoryEnabled: _cardFlipEnabled,
    haptic: HapticFeedback.selectionClick,
  );

  /// Warm ascending chime (C5 -> G5) + light impact haptic for "Got It".
  Future<void> playGotIt() => _play(
    soundGotIt,
    categoryEnabled: _masteryEnabled,
    haptic: HapticFeedback.lightImpact,
  );

  /// Gentle Cosmic sparkle arpeggio + medium impact haptic on deck completion.
  Future<void> playDeckComplete() => _play(
    soundDeckComplete,
    categoryEnabled: _masteryEnabled,
    haptic: HapticFeedback.mediumImpact,
  );

  /// Calm resonant bell chime + medium impact haptic on Pomodoro completion.
  Future<void> playPomodoroDone() => _play(
    soundPomodoroDone,
    categoryEnabled: _pomodoroEnabled,
    haptic: HapticFeedback.mediumImpact,
  );

  /// Soft warm bubble pop + selection click haptic for capture & nudges.
  Future<void> playPop() => _play(
    soundPop,
    categoryEnabled: _mascotEnabled,
    haptic: HapticFeedback.selectionClick,
  );

  /// Warm two-note Owli hoot + selection click haptic for mascot interactions.
  Future<void> playHoot() => _play(
    soundHoot,
    categoryEnabled: _mascotEnabled,
    haptic: HapticFeedback.selectionClick,
  );

  /// Plays a preview clip at the current [volume] (bypassing category gates)
  /// plus a light haptic pulse when [hapticsEnabled] is true.
  Future<void> previewSound(String soundKey) async {
    if (_hapticsEnabled) {
      _fireHaptic(HapticFeedback.lightImpact);
    }

    if (!_canUseNativeChannel) return;

    try {
      await _channel.invokeMethod<bool>('preview', <String, Object>{
        'sound': soundKey,
      });
    } catch (_) {
      // Safe no-op in widget tests or non-Android platforms.
    }
  }

  Future<void> _play(
    String soundKey, {
    required bool categoryEnabled,
    required Future<void> Function() haptic,
  }) async {
    if (_hapticsEnabled) {
      _fireHaptic(haptic);
    }

    if (!_masterEnabled || !categoryEnabled || _volume <= 0.0) return;
    if (!_canUseNativeChannel) return;

    try {
      await _channel.invokeMethod<bool>('play', <String, Object>{
        'sound': soundKey,
      });
    } catch (_) {
      // Safe no-op in widget tests or non-Android platforms.
    }
  }

  void _fireHaptic(Future<void> Function() haptic) {
    try {
      unawaited(haptic());
    } catch (_) {
      // Ignore haptic errors on devices without vibrators.
    }
  }

  Future<void> _persistAllToSharedPreferences() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKeyMasterEnabled, _masterEnabled);
      await prefs.setBool(_prefKeyHapticsEnabled, _hapticsEnabled);
      await prefs.setDouble(_prefKeyVolume, _volume);
      await prefs.setBool(_prefKeyCardFlip, _cardFlipEnabled);
      await prefs.setBool(_prefKeyMastery, _masteryEnabled);
      await prefs.setBool(_prefKeyPomodoro, _pomodoroEnabled);
      await prefs.setBool(_prefKeyMascot, _mascotEnabled);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  Future<void> _sendUpdateSettingsToNative(Map<String, Object> payload) async {
    try {
      await _channel.invokeMethod<bool>('updateSettings', payload);
    } catch (_) {
      // Safe no-op in tests or unsupported platforms.
    }
  }

  /// Resets in-memory state between unit/widget tests.
  @visibleForTesting
  void resetForTest() {
    _masterEnabled = true;
    _hapticsEnabled = true;
    _volume = defaultVolume;
    _cardFlipEnabled = true;
    _masteryEnabled = true;
    _pomodoroEnabled = true;
    _mascotEnabled = true;
    enabled.value = true;
    allowChannelInTests = false;
    notifyListeners();
  }
}
