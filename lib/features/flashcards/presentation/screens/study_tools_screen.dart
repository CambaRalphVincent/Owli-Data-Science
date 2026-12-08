import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../data/repositories/study_group_repository.dart';
import '../../data/services/study_reminder_service.dart';
import '../../domain/models/study_goal.dart';
import '../../domain/models/study_streak.dart';
import '../../domain/repositories/study_repository.dart';
import 'study_calendar_screen.dart';
import 'study_groups_screen.dart';
import 'study_insights_screen.dart';

class StudyToolsScreen extends StatefulWidget {
  const StudyToolsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<StudyToolsScreen> createState() => _StudyToolsScreenState();
}

class _StudyToolsScreenState extends State<StudyToolsScreen>
    with WidgetsBindingObserver {
  static const List<int> _focusPresets = <int>[25, 50];
  static const List<int> _breakPresets = <int>[5, 10];

  Timer? _ticker;
  DateTime? _deadline;
  int _focusMinutes = 25;
  int _breakMinutes = 5;
  int _remainingSeconds = 25 * 60;
  bool _running = false;
  bool _isBreak = false;
  bool _loading = true;
  StudyStreak _streak = const StudyStreak(
    currentDays: 0,
    longestDays: 0,
    totalStudyDays: 0,
  );
  StudyGoal _goal = StudyGoal.defaults;
  TimeOfDay? _reminderTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _running) {
      _tick();
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } else if (state == AppLifecycleState.paused) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _load() async {
    try {
      final List<Object> values = await Future.wait<Object>(<Future<Object>>[
        widget.repository.fetchStudyStreak(),
        StudyReminderService.instance.loadDailyReminder().then<Object>(
          (TimeOfDay? value) => value ?? _DisabledReminder.instance,
        ),
        widget.repository.fetchStudyGoal(),
      ]);
      if (!mounted) return;
      setState(() {
        _streak = values[0] as StudyStreak;
        final Object reminder = values[1];
        _reminderTime = reminder is TimeOfDay ? reminder : null;
        _goal = values[2] as StudyGoal;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editWeeklyGoals() async {
    final TextEditingController cardsController = TextEditingController(
      text: _goal.weeklyCardTarget.toString(),
    );
    final TextEditingController minutesController = TextEditingController(
      text: _goal.weeklyFocusMinuteTarget.toString(),
    );
    String? validationError;

    final StudyGoal? selected = await showDialog<StudyGoal>(
      context: context,
      barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: CosmicModalEntrance(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(
                  color: AppColors.lavenderBorder,
                  width: 1.4,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.cosmicGradientBottom.withValues(
                      alpha: 0.34,
                    ),
                    blurRadius: 32,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.warmCream,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.flag_rounded,
                        color: AppColors.warmGold,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Weekly study goals',
                    textAlign: TextAlign.center,
                    style: AppTypography.sectionTitle().copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: cardsController,
                    keyboardType: TextInputType.number,
                    style: AppTypography.body(),
                    decoration: const InputDecoration(
                      labelText: 'Cards reviewed (0 to disable)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: minutesController,
                    keyboardType: TextInputType.number,
                    style: AppTypography.body(),
                    decoration: const InputDecoration(
                      labelText: 'Focus minutes (0 to disable)',
                    ),
                  ),
                  if (validationError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        validationError!,
                        style: AppTypography.caption(
                          color: AppColors.destructiveRed,
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.softLavender,
                            foregroundColor: AppColors.deepPlum,
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            final int? cards = int.tryParse(
                              cardsController.text.trim(),
                            );
                            final int? minutes = int.tryParse(
                              minutesController.text.trim(),
                            );
                            if (cards == null ||
                                minutes == null ||
                                cards < 0 ||
                                cards > 5000 ||
                                minutes < 0 ||
                                minutes > 3000 ||
                                (cards == 0 && minutes == 0)) {
                              setDialogState(() {
                                validationError =
                                    'Choose at least one target. Cards: 0–5000; minutes: 0–3000.';
                              });
                              return;
                            }
                            Navigator.pop(
                              dialogContext,
                              StudyGoal(
                                weeklyCardTarget: cards,
                                weeklyFocusMinuteTarget: minutes,
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.cosmicViolet,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text('Save goals'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    cardsController.dispose();
    minutesController.dispose();
    if (selected == null || !mounted) return;

    try {
      await widget.repository.saveStudyGoal(selected);
      if (!mounted) return;
      setState(() => _goal = selected);
      showCosmicSnackBar(context, 'Weekly goals saved.');
    } catch (_) {
      if (!mounted) return;
      showCosmicSnackBar(
        context,
        'Could not save weekly goals. Try again.',
        isError: true,
      );
    }
  }

  Widget _weeklyGoalProgress({
    required String label,
    required int current,
    required int target,
    required String unit,
    required Color barColor,
  }) {
    final bool disabled = target == 0;
    final double progress = disabled
        ? 0
        : (current / target).clamp(0, 1).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                label,
                style: AppTypography.body().copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                disabled ? 'Off' : '$current / $target $unit',
                style: AppTypography.label(color: AppColors.mutedPlum),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: AppColors.softLavender,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }

  void _setPresets({int? focus, int? rest}) {
    if (_running) return;
    setState(() {
      if (focus != null) _focusMinutes = focus;
      if (rest != null) _breakMinutes = rest;
      _remainingSeconds = (_isBreak ? _breakMinutes : _focusMinutes) * 60;
    });
  }

  void _start() {
    if (_remainingSeconds <= 0) {
      _remainingSeconds = (_isBreak ? _breakMinutes : _focusMinutes) * 60;
    }
    setState(() {
      _running = true;
      _deadline = DateTime.now().add(Duration(seconds: _remainingSeconds));
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _pause() {
    _tick();
    _ticker?.cancel();
    _ticker = null;
    if (mounted) {
      setState(() {
        _running = false;
        _deadline = null;
      });
    }
  }

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    setState(() {
      _running = false;
      _deadline = null;
      _isBreak = false;
      _remainingSeconds = _focusMinutes * 60;
    });
  }

  void _tick() {
    final DateTime? deadline = _deadline;
    if (!_running || deadline == null) return;
    final int remaining = deadline.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      _ticker?.cancel();
      _ticker = null;
      _running = false;
      _deadline = null;
      unawaited(_finishPhase());
      return;
    }
    if (mounted) setState(() => _remainingSeconds = remaining);
  }

  Future<void> _finishPhase() async {
    final bool wasFocus = !_isBreak;
    if (wasFocus) {
      try {
        await widget.repository.recordFocusSession(
          focusMinutes: _focusMinutes,
        );
        _streak = await widget.repository.fetchStudyStreak();
      } catch (_) {
        // Timer still completes if cloud activity logging is unavailable.
      }
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _deadline = null;
      _isBreak = wasFocus;
      _remainingSeconds = (wasFocus ? _breakMinutes : _focusMinutes) * 60;
    });
    showCosmicSnackBar(
      context,
      wasFocus
          ? 'Focus complete. Your study time and streak were saved.'
          : 'Break complete. Ready for another focus session?',
    );
  }

  Future<void> _toggleReminder() async {
    if (_reminderTime != null) {
      await StudyReminderService.instance.cancelDailyReminder();
      if (mounted) setState(() => _reminderTime = null);
      return;
    }

    final TimeOfDay? selected = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (selected == null) return;
    final bool scheduled = await StudyReminderService.instance
        .scheduleDailyReminder(selected);
    if (!mounted) return;
    if (scheduled) {
      setState(() => _reminderTime = selected);
      showCosmicSnackBar(context, 'Daily study reminder enabled.');
    } else {
      showCosmicSnackBar(
        context,
        'Allow notifications in system settings to enable reminders.',
        isError: true,
      );
    }
  }

  String get _clock {
    final int minutes = _remainingSeconds ~/ 60;
    final int seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  double get _timerProgress {
    final int totalSeconds = (_isBreak ? _breakMinutes : _focusMinutes) * 60;
    if (totalSeconds <= 0) return 0.0;
    return (_remainingSeconds / totalSeconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final Color timerAccent = _isBreak
        ? AppColors.brightAqua
        : AppColors.cosmicViolet;
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 16, 6),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface,
                        foregroundColor: AppColors.deepPlum,
                        fixedSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.chevron_left_rounded, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Study tools', style: AppTypography.screenTitle()),
                          const SizedBox(height: 2),
                          Text(
                            'Pomodoro, streaks & weekly goals',
                            style: AppTypography.screenSubtitle(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const OwliMascotBadge.header(),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: <Widget>[
                    CosmicEntrance(
                      index: 0,
                      child: _sectionCard(
                        title: 'Study streak',
                        icon: Icons.local_fire_department_rounded,
                        iconColor: AppColors.warmGold,
                        iconBg: AppColors.warmCream,
                        showBackPlate: true,
                        child: _loading
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: const LinearProgressIndicator(
                                  minHeight: 8,
                                  backgroundColor: AppColors.softLavender,
                                ),
                              )
                            : Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _statTile(
                                      title: 'Current',
                                      value: '${_streak.currentDays} days',
                                      tint: AppColors.warmCream,
                                      accent: AppColors.warmGold,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _statTile(
                                      title: 'Longest',
                                      value: '${_streak.longestDays} days',
                                      tint: AppColors.softLavender,
                                      accent: AppColors.cosmicViolet,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _statTile(
                                      title: 'Study days',
                                      value: '${_streak.totalStudyDays}',
                                      tint: const Color(0xFFE0FAFE),
                                      accent: const Color(0xFF0891B2),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 1,
                      child: _sectionCard(
                        title: 'Weekly goals & achievements',
                        icon: Icons.emoji_events_rounded,
                        iconColor: AppColors.cosmicViolet,
                        iconBg: AppColors.softLavender,
                        child: _loading
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: const LinearProgressIndicator(
                                  minHeight: 8,
                                  backgroundColor: AppColors.softLavender,
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  _weeklyGoalProgress(
                                    label: 'Cards reviewed',
                                    current: _streak.weeklyCardsReviewed,
                                    target: _goal.weeklyCardTarget,
                                    unit: 'cards',
                                    barColor: AppColors.cosmicVioletLight,
                                  ),
                                  _weeklyGoalProgress(
                                    label: 'Focus time',
                                    current: _streak.weeklyFocusMinutes,
                                    target: _goal.weeklyFocusMinuteTarget,
                                    unit: 'min',
                                    barColor: AppColors.brightAqua,
                                  ),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: _editWeeklyGoals,
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.cosmicViolet,
                                      ),
                                      icon: const Icon(
                                        Icons.flag_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Edit weekly goals'),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Badges',
                                    style: AppTypography.cardTitle(),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: _streak.achievements().map((
                                      StudyAchievement achievement,
                                    ) {
                                      return Tooltip(
                                        message: achievement.detail,
                                        child: Chip(
                                          avatar: Icon(
                                            achievement.unlocked
                                                ? Icons
                                                      .workspace_premium_rounded
                                                : Icons.lock_outline_rounded,
                                            size: 18,
                                            color: achievement.unlocked
                                                ? AppColors.warmGold
                                                : AppColors.mutedPlum,
                                          ),
                                          label: Text(
                                            achievement.title,
                                            style: AppTypography.caption(
                                              color: achievement.unlocked
                                                  ? AppColors
                                                        .warmCreamForeground
                                                  : AppColors.mutedPlum,
                                            ).copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          backgroundColor: achievement.unlocked
                                              ? AppColors.warmCream
                                              : AppColors.softLavender,
                                          side: BorderSide(
                                            color: achievement.unlocked
                                                ? AppColors.warmGold.withValues(
                                                    alpha: 0.45,
                                                  )
                                                : AppColors.lavenderBorder,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 2,
                      child: _sectionCard(
                        title: 'Study groups',
                        icon: Icons.groups_rounded,
                        iconColor: AppColors.cosmicViolet,
                        iconBg: AppColors.softLavender,
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (BuildContext context) =>
                                    StudyGroupsScreen(
                                      repository: StudyGroupRepository(),
                                    ),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.cosmicViolet,
                              backgroundColor: AppColors.softLavender,
                              side: const BorderSide(
                                color: AppColors.lavenderBorder,
                              ),
                            ),
                            icon: const Icon(Icons.groups_outlined),
                            label: const Text('Open groups and task boards'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 3,
                      child: _sectionCard(
                        title: 'Progress insights',
                        icon: Icons.insights_rounded,
                        iconColor: const Color(0xFF0891B2),
                        iconBg: const Color(0xFFE0FAFE),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (BuildContext context) =>
                                    StudyInsightsScreen(
                                      repository: widget.repository,
                                    ),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.cosmicViolet,
                              backgroundColor: AppColors.softLavender,
                              side: const BorderSide(
                                color: AppColors.lavenderBorder,
                              ),
                            ),
                            icon: const Icon(Icons.insights_outlined),
                            label: const Text('View study history'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 4,
                      child: _sectionCard(
                        title: 'Study calendar',
                        icon: Icons.calendar_month_rounded,
                        iconColor: AppColors.warmGold,
                        iconBg: AppColors.warmCream,
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (BuildContext context) =>
                                    StudyCalendarScreen(
                                      repository: widget.repository,
                                    ),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.cosmicViolet,
                              backgroundColor: AppColors.softLavender,
                              side: const BorderSide(
                                color: AppColors.lavenderBorder,
                              ),
                            ),
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: const Text('Open study calendar'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 5,
                      child: _sectionCard(
                        title: _isBreak ? 'Break timer' : 'Pomodoro focus',
                        icon: _isBreak
                            ? Icons.coffee_rounded
                            : Icons.timer_rounded,
                        iconColor: timerAccent,
                        iconBg: _isBreak
                            ? const Color(0xFFE0FAFE)
                            : AppColors.softLavender,
                        showBackPlate: true,
                        child: Column(
                          children: <Widget>[
                            SizedBox(
                              width: 196,
                              height: 196,
                              child: CustomPaint(
                                painter: _PomodoroRingPainter(
                                  progress: _timerProgress,
                                  accentColor: timerAccent,
                                  isBreak: _isBreak,
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _isBreak
                                              ? const Color(0xFFE0FAFE)
                                              : AppColors.warmCream,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          _isBreak ? 'Break' : 'Focus',
                                          style: AppTypography.caption(
                                            color: _isBreak
                                                ? const Color(0xFF0E7490)
                                                : AppColors.warmCreamForeground,
                                          ).copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _clock,
                                        style: AppTypography.statNumber(
                                          color: AppColors.deepPlum,
                                          fontSize: 44,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: _focusPresets.map((int value) {
                                final bool selected = _focusMinutes == value;
                                return ChoiceChip(
                                  label: Text('Focus $value min'),
                                  selected: selected,
                                  selectedColor: AppColors.cosmicViolet,
                                  labelStyle: AppTypography.caption(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.deepPlum,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                  onSelected: _running
                                      ? null
                                      : (_) => _setPresets(focus: value),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: _breakPresets.map((int value) {
                                final bool selected = _breakMinutes == value;
                                return ChoiceChip(
                                  label: Text('Break $value min'),
                                  selected: selected,
                                  selectedColor: const Color(0xFF0891B2),
                                  labelStyle: AppTypography.caption(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.deepPlum,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                  onSelected: _running
                                      ? null
                                      : (_) => _setPresets(rest: value),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _running ? _pause : _start,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _isBreak
                                          ? const Color(0xFF0891B2)
                                          : AppColors.cosmicViolet,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: Icon(
                                      _running
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                    label: Text(_running ? 'Pause' : 'Start'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton.icon(
                                  onPressed: _reset,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.deepPlum,
                                    backgroundColor: AppColors.softLavender,
                                    side: const BorderSide(
                                      color: AppColors.lavenderBorder,
                                    ),
                                  ),
                                  icon: const Icon(Icons.restart_alt_rounded),
                                  label: const Text('Reset'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _isBreak
                                  ? 'Choose a break, then start when you are ready.'
                                  : 'Completed focus blocks add minutes to your study history.',
                              textAlign: TextAlign.center,
                              style: AppTypography.caption(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _sectionCard(
                      title: 'Daily study reminder',
                      icon: Icons.notifications_active_rounded,
                      iconColor: AppColors.cosmicVioletLight,
                      iconBg: AppColors.softLavender,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.cosmicViolet,
                        title: Text(
                          'Remind me to study',
                          style: AppTypography.cardTitle(),
                        ),
                        subtitle: Text(
                          _reminderTime == null
                              ? 'Off'
                              : 'Every day at ${_reminderTime!.format(context)}',
                          style: AppTypography.bodyMuted(),
                        ),
                        value: _reminderTime != null,
                        onChanged: (_) => _toggleReminder(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required Widget child,
    bool showBackPlate = false,
  }) {
    return CosmicCard(
      showBackPlate: showBackPlate,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, style: AppTypography.sectionTitle()),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _statTile({
    required String title,
    required String value,
    required Color tint,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.statNumber(
              color: AppColors.deepPlum,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption(color: accent),
          ),
        ],
      ),
    );
  }
}

class _PomodoroRingPainter extends CustomPainter {
  const _PomodoroRingPainter({
    required this.progress,
    required this.accentColor,
    required this.isBreak,
  });

  final double progress;
  final Color accentColor;
  final bool isBreak;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = (size.shortestSide * 0.5) - 10;
    final Rect arcRect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.softLavender
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );

    if (progress <= 0) return;
    final SweepGradient gradient = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: (3 * math.pi) / 2,
      colors: isBreak
          ? const <Color>[
              Color(0xFF0891B2),
              AppColors.brightAqua,
              AppColors.cosmicAqua,
            ]
          : const <Color>[
              AppColors.cosmicViolet,
              AppColors.primaryPurple,
              AppColors.warmGold,
            ],
    );

    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..shader = gradient.createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PomodoroRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isBreak != isBreak;
  }
}

enum _DisabledReminder { instance }
