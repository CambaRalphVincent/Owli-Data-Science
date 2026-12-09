import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Listens for highlighted text shared from Android's system text-selection
/// menu via `Intent.ACTION_PROCESS_TEXT` ("Add to Owli").
///
/// Safely no-ops on Web and non-Android platforms, and exposes
/// [simulateIncomingText] so widget tests and desktop previews can trigger
/// the highlight-capture flow deterministically without native intents.
class ProcessTextCaptureService {
  ProcessTextCaptureService._();

  static const String channelName = 'com.example.owli/process_text';
  static const int maxCapturedLength = 8000;

  static final ProcessTextCaptureService instance =
      ProcessTextCaptureService._();

  static const MethodChannel _channel = MethodChannel(channelName);

  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  bool _initialized = false;
  String? _bufferedText;

  /// Broadcast stream emitting normalized captured excerpts when Android
  /// delivers a warm-start `PROCESS_TEXT` intent or when
  /// [simulateIncomingText] is invoked.
  Stream<String> get onTextReceived => _controller.stream;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Registers the native method-call handler once on Android.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!_isAndroid) return;
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
    } on MissingPluginException {
      // Safe no-op in tests or environments without the native channel.
    }
  }

  /// Fetches and clears any cold-start `PROCESS_TEXT` excerpt buffered on the
  /// native Android activity or in memory before listeners attached.
  Future<String?> consumeInitialText() async {
    final String? buffered = _bufferedText;
    if (buffered != null) {
      _bufferedText = null;
      return buffered;
    }

    if (!_isAndroid) return null;

    try {
      final String? raw = await _channel.invokeMethod<String>(
        'getInitialProcessText',
      );
      return _normalize(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Test and preview helper that simulates an incoming Android `PROCESS_TEXT`
  /// highlight without requiring a native intent.
  void simulateIncomingText(String text) {
    final String? normalized = _normalize(text);
    if (normalized == null) return;
    _emit(normalized);
  }

  /// Clears buffered state between tests.
  @visibleForTesting
  void resetForTest() {
    _bufferedText = null;
    _initialized = false;
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onProcessTextReceived') return;
    final Object? args = call.arguments;
    if (args is! String) return;
    final String? normalized = _normalize(args);
    if (normalized == null) return;
    _emit(normalized);
  }

  void _emit(String text) {
    if (_controller.hasListener) {
      _controller.add(text);
    } else {
      _bufferedText = text;
    }
  }

  String? _normalize(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > maxCapturedLength) {
      return trimmed.substring(0, maxCapturedLength);
    }
    return trimmed;
  }
}
