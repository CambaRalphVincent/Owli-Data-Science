import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/services/owli_sound_service.dart';
import '../../data/services/study_bubble_service.dart';
import '../repositories/study_repository.dart';

/// Shared Pomodoro timer state synchronized across [HomeScreen],
/// [AppShell]'s persistent mini-timer bar, and [StudyToolsScreen].
class PomodoroTimerController extends ChangeNotifier {
  PomodoroTimerController._();

  static final PomodoroTimerController instance = PomodoroTimerController._();

  static const int defaultFocusMinutes = 25;
  static const int defaultBreakMinutes = 5;

  int _selectedFocusMinutes = defaultFocusMinutes;
  int _selectedBreakMinutes = defaultBreakMinutes;
  int _remainingSeconds = defaultFocusMinutes * 60;
  bool _isRunning = false;
  bool _isPaused = false;
  bool _isBreak = false;
  DateTime? _deadline;
  Timer? _ticker;
  StudyRepository? _repository;
  int _completionVersion = 0;
  bool? _lastCompletedWasFocus;

  int get selectedFocusMinutes => _selectedFocusMinutes;
  int get selectedBreakMinutes => _selectedBreakMinutes;
  int get remainingSeconds => _remainingSeconds;
  int get totalSeconds =>
      (_isBreak ? _selectedBreakMinutes : _selectedFocusMinutes) * 60;
  bool get isRunning => _isRunning;
  bool get isPaused => _isPaused;
  bool get isActive => _isRunning || _isPaused;
  bool get isBreak => _isBreak;
  int? get endTimeMs => _isRunning ? _deadline?.millisecondsSinceEpoch : null;
  int get completionVersion => _completionVersion;
  bool? get lastCompletedWasFocus => _lastCompletedWasFocus;

  double get progress {
    final int total = totalSeconds;
    if (total <= 0) return 0.0;
    return (_remainingSeconds / total).clamp(0.0, 1.0);
  }

  String get formattedTime {
    final int minutes = _remainingSeconds ~/ 60;
    final int seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void attachRepository(StudyRepository? repository) {
    if (repository != null) {
      _repository = repository;
    }
  }

  void setPresets({int? focusMinutes, int? breakMinutes}) {
    if (_isRunning) return;
    if (focusMinutes != null && focusMinutes > 0) {
      _selectedFocusMinutes = focusMinutes;
    }
    if (breakMinutes != null && breakMinutes > 0) {
      _selectedBreakMinutes = breakMinutes;
    }
    _isPaused = false;
    _deadline = null;
    _remainingSeconds = totalSeconds;
    _syncPomodoroToBubble();
    notifyListeners();
  }

  void switchMode({required bool isBreak}) {
    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _isPaused = false;
    _deadline = null;
    _isBreak = isBreak;
    _remainingSeconds = totalSeconds;
    _syncPomodoroToBubble();
    notifyListeners();
  }

  void start({int? focusMinutes, bool? isBreak}) {
    if (isBreak != null) {
      _isBreak = isBreak;
    }
    if (focusMinutes != null && focusMinutes > 0) {
      _selectedFocusMinutes = focusMinutes;
      if (!_isBreak) {
        _remainingSeconds = _selectedFocusMinutes * 60;
      }
    }
    if (_remainingSeconds <= 0 || (!_isRunning && !_isPaused)) {
      _remainingSeconds = totalSeconds;
    }
    _isRunning = true;
    _isPaused = false;
    _deadline = DateTime.now().add(Duration(seconds: _remainingSeconds));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _syncPomodoroToBubble();
    notifyListeners();
  }

  void pause() {
    if (!_isRunning) return;
    final DateTime? deadline = _deadline;
    if (deadline != null) {
      final int remaining = deadline.difference(DateTime.now()).inSeconds;
      if (remaining <= 0) {
        _completeFromTick();
        return;
      }
      _remainingSeconds = remaining;
    }
    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _isPaused = true;
    _deadline = null;
    _syncPomodoroToBubble();
    notifyListeners();
  }

  void resume() {
    if (_isRunning) return;
    if (_remainingSeconds <= 0) {
      _remainingSeconds = totalSeconds;
    }
    _isRunning = true;
    _isPaused = false;
    _deadline = DateTime.now().add(Duration(seconds: _remainingSeconds));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _syncPomodoroToBubble();
    notifyListeners();
  }

  void togglePauseResume() {
    if (_isRunning) {
      pause();
    } else if (_isPaused) {
      resume();
    } else {
      start();
    }
  }

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _isPaused = false;
    _deadline = null;
    _isBreak = false;
    _remainingSeconds = _selectedFocusMinutes * 60;
    _syncPomodoroToBubble();
    notifyListeners();
  }

  /// Applies a Pomodoro state snapshot originating from the native Android
  /// Study Bubble quick-control bar without echoing back over the method
  /// channel.
  void applyExternalState({
    required bool isActive,
    required bool isRunning,
    required bool isBreak,
    required int remainingSeconds,
    required int totalSeconds,
    int? endTimeMs,
  }) {
    _ticker?.cancel();
    _ticker = null;
    _isBreak = isBreak;

    if (totalSeconds > 0 && totalSeconds % 60 == 0) {
      final int minutes = (totalSeconds ~/ 60).clamp(1, 180);
      if (isBreak) {
        _selectedBreakMinutes = minutes;
      } else {
        _selectedFocusMinutes = minutes;
      }
    }

    final int effectiveTotal = totalSeconds > 0 ? totalSeconds : this.totalSeconds;

    if (!isActive) {
      _isRunning = false;
      _isPaused = false;
      _deadline = null;
      _remainingSeconds = effectiveTotal;
      notifyListeners();
      return;
    }

    if (isRunning) {
      int computedRemaining = remainingSeconds;
      DateTime? targetDeadline;
      if (endTimeMs != null && endTimeMs > 0) {
        targetDeadline = DateTime.fromMillisecondsSinceEpoch(endTimeMs);
        final int diffMs = targetDeadline.difference(DateTime.now()).inMilliseconds;
        computedRemaining = diffMs <= 0 ? 0 : ((diffMs + 999) ~/ 1000);
      }

      if (computedRemaining <= 0) {
        _isRunning = false;
        _isPaused = false;
        _deadline = null;
        _remainingSeconds = effectiveTotal;
        notifyListeners();
        return;
      }

      _isRunning = true;
      _isPaused = false;
      _remainingSeconds = computedRemaining.clamp(1, effectiveTotal);
      _deadline =
          targetDeadline ??
          DateTime.now().add(Duration(seconds: _remainingSeconds));
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      notifyListeners();
      return;
    }

    // Active and paused.
    _isRunning = false;
    _isPaused = true;
    _deadline = null;
    _remainingSeconds = remainingSeconds.clamp(0, effectiveTotal);
    notifyListeners();
  }

  void handleAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isRunning) {
      _tick();
      if (_isRunning) {
        _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
    } else if (state == AppLifecycleState.paused) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// Cancels any active timer and resets all state so widget tests never leak
  /// pending [Timer]s across test cases.
  void resetForTest() {
    _ticker?.cancel();
    _ticker = null;
    _deadline = null;
    _repository = null;
    _selectedFocusMinutes = defaultFocusMinutes;
    _selectedBreakMinutes = defaultBreakMinutes;
    _remainingSeconds = defaultFocusMinutes * 60;
    _isRunning = false;
    _isPaused = false;
    _isBreak = false;
    _completionVersion = 0;
    _lastCompletedWasFocus = null;
    notifyListeners();
  }

  void _tick() {
    final DateTime? deadline = _deadline;
    if (!_isRunning || deadline == null) return;
    final int remaining = deadline.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      _completeFromTick();
      return;
    }
    if (_remainingSeconds != remaining) {
      _remainingSeconds = remaining;
      notifyListeners();
    }
  }

  void _completeFromTick() {
    _ticker?.cancel();
    _ticker = null;
    _isRunning = false;
    _isPaused = false;
    _deadline = null;
    unawaited(_finishPhase());
  }

  Future<void> _finishPhase() async {
    final bool wasFocus = !_isBreak;
    if (wasFocus && _repository != null) {
      try {
        await _repository!.recordFocusSession(
          focusMinutes: _selectedFocusMinutes,
        );
      } catch (_) {
        // Timer still completes if activity logging is unavailable.
      }
    }
    _isBreak = wasFocus;
    _remainingSeconds = totalSeconds;
    _lastCompletedWasFocus = wasFocus;
    _completionVersion++;
    unawaited(OwliSoundService.instance.playPomodoroDone());
    _syncPomodoroToBubble();
    notifyListeners();
  }

  void _syncPomodoroToBubble() {
    unawaited(
      StudyBubbleService.instance.syncPomodoroState(
        isActive: isActive,
        isRunning: _isRunning,
        isBreak: _isBreak,
        remainingSeconds: _remainingSeconds,
        totalSeconds: totalSeconds,
        endTimeMs: endTimeMs,
      ),
    );
  }
}
