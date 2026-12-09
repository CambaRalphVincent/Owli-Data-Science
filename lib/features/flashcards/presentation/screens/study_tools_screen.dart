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
import '../../domain/services/pomodoro_timer_controller.dart';
import 'study_bubble_screen.dart';
import 'study_calendar_screen.dart';
import 'study_groups_screen.dart';
import 'study_insights_screen.dart';

/// Cosmic Purple Study Tools hub featuring the Pomodoro Focus/Break timer
/// (clean white card framing a dark-space Galaxy circular orb dial & gradient
/// progress ring), study streak stats, weekly goals, achievements, and the
/// [StudyBubbleScreen] & Doomscroll Shield launcher.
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

  final PomodoroTimerController _timer = PomodoroTimerController.instance;
  late int _lastObservedCompletionVersion;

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
    _timer.attachRepository(widget.repository);
    _lastObservedCompletionVersion = _timer.completionVersion;
    _timer.addListener(_onTimerChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant StudyToolsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      _timer.attachRepository(widget.repository);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.removeListener(_onTimerChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer.handleAppLifecycleState(state);
  }

  void _onTimerChanged() {
    if (!mounted) return;
    if (_timer.completionVersion != _lastObservedCompletionVersion) {
      _lastObservedCompletionVersion = _timer.completionVersion;
      final bool wasFocus = _timer.lastCompletedWasFocus ?? true;
      if (wasFocus) {
        unawaited(_refreshStreak());
      }
      showCosmicSnackBar(
        context,
        wasFocus
            ? 'Focus complete. Your study time and streak were saved.'
            : 'Break complete. Ready for another focus session?',
      );
    }
    setState(() {});
  }

  Future<void> _refreshStreak() async {
    try {
      final StudyStreak updated = await widget.repository.fetchStudyStreak();
      if (mounted) {
        setState(() => _streak = updated);
      }
    } catch (_) {
      // Keep current streak displayed if refresh fails.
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
                    child: CosmicIconBadge(
                      icon: Icons.flag_rounded,
                      tone: CosmicBadgeTone.amber,
                      size: 52,
                      iconSize: 26,
                      borderRadius: BorderRadius.circular(16),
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
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body().copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
    _timer.setPresets(focusMinutes: focus, breakMinutes: rest);
  }

  void _toggleTimer() {
    _timer.attachRepository(widget.repository);
    _timer.togglePauseResume();
  }

  void _reset() {
    _timer.reset();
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

  @override
  Widget build(BuildContext context) {
    final bool isBreak = _timer.isBreak;
    final bool isRunning = _timer.isRunning;
    final bool isPaused = _timer.isPaused;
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
                        title: isBreak ? 'Break timer' : 'Pomodoro focus',
                        icon: isBreak
                            ? Icons.coffee_rounded
                            : Icons.timer_rounded,
                        tone: isBreak
                            ? CosmicBadgeTone.aqua
                            : CosmicBadgeTone.violet,
                        showBackPlate: true,
                        child: Column(
                          children: <Widget>[
                            _buildGalaxyPomodoroOrb(isBreak: isBreak),
                            const SizedBox(height: 16),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: _focusPresets.map((int value) {
                                final bool selected =
                                    _timer.selectedFocusMinutes == value;
                                return FilterChip(
                                  label: Text('Focus $value min'),
                                  selected: selected,
                                  selectedColor: AppColors.cosmicViolet,
                                  backgroundColor: AppColors.softLavender,
                                  disabledColor: selected
                                      ? AppColors.cosmicViolet
                                      : AppColors.softLavender,
                                  checkmarkColor: Colors.white,
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.cosmicViolet
                                        : AppColors.lavenderBorder,
                                  ),
                                  labelStyle: AppTypography.caption(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.deepPlum,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                  onSelected: isRunning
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
                                final bool selected =
                                    _timer.selectedBreakMinutes == value;
                                return FilterChip(
                                  label: Text('Break $value min'),
                                  selected: selected,
                                  selectedColor: const Color(0xFF0891B2),
                                  backgroundColor: AppColors.softLavender,
                                  disabledColor: selected
                                      ? const Color(0xFF0891B2)
                                      : AppColors.softLavender,
                                  checkmarkColor: Colors.white,
                                  side: BorderSide(
                                    color: selected
                                        ? const Color(0xFF0891B2)
                                        : AppColors.lavenderBorder,
                                  ),
                                  labelStyle: AppTypography.caption(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.deepPlum,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                  onSelected: isRunning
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
                                    key: const ValueKey(
                                      'study_tools_primary_timer_button',
                                    ),
                                    onPressed: _toggleTimer,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isBreak
                                          ? const Color(0xFF0891B2)
                                          : AppColors.cosmicViolet,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: Icon(
                                      isRunning
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                    label: Text(
                                      isRunning
                                          ? 'Pause'
                                          : (isPaused ? 'Resume' : 'Start'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton.icon(
                                  key: const ValueKey(
                                    'study_tools_reset_timer_button',
                                  ),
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
                              isBreak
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
                    CosmicEntrance(
                      index: 1,
                      child: _sectionCard(
                        title: 'Study streak',
                        icon: Icons.local_fire_department_rounded,
                        tone: CosmicBadgeTone.amber,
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
                      index: 2,
                      child: _sectionCard(
                        title: 'Floating Study Bubble',
                        icon: Icons.bubble_chart_rounded,
                        tone: CosmicBadgeTone.aqua,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Float quick flashcards over other apps and enable the Doomscroll Shield.',
                              style: AppTypography.bodyMuted(),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const ValueKey(
                                  'study_tools_open_bubble_button',
                                ),
                                onPressed: () =>
                                    Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (BuildContext context) =>
                                            StudyBubbleScreen(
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
                                icon: const Icon(Icons.bubble_chart_outlined),
                                label: const Text(
                                  'Open Study Bubble & Shield',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CosmicEntrance(
                      index: 3,
                      child: _sectionCard(
                        title: 'Weekly goals & achievements',
                        icon: Icons.emoji_events_rounded,
                        tone: CosmicBadgeTone.violet,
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
                      index: 3,
                      child: _sectionCard(
                        title: 'Study groups',
                        icon: Icons.groups_rounded,
                        tone: CosmicBadgeTone.rose,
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
                      index: 4,
                      child: _sectionCard(
                        title: 'Progress insights',
                        icon: Icons.insights_rounded,
                        tone: CosmicBadgeTone.aqua,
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
                      index: 5,
                      child: _sectionCard(
                        title: 'Study calendar',
                        icon: Icons.calendar_month_rounded,
                        tone: CosmicBadgeTone.emerald,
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
                    _sectionCard(
                      title: 'Daily study reminder',
                      icon: Icons.notifications_active_rounded,
                      tone: CosmicBadgeTone.amber,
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
    required CosmicBadgeTone tone,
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
              CosmicIconBadge(
                icon: icon,
                tone: tone,
                size: 42,
                iconSize: 21,
                borderRadius: BorderRadius.circular(14),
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
  Widget _buildGalaxyPomodoroOrb({required bool isBreak}) {
    const double outerSize = 218;
    const double dialSize = 196;

    return SizedBox(
      key: const ValueKey('study_tools_galaxy_pomodoro_orb'),
      width: outerSize,
      height: outerSize,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // Self-contained deep-space circular orb dial with soft outer aura.
          Container(
            width: dialSize,
            height: dialSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: (isBreak
                          ? const Color(0xFF06B6D4)
                          : const Color(0xFF8B5CF6))
                      .withValues(alpha: 0.34),
                  blurRadius: 24,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: (isBreak
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFFF5B041))
                      .withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipOval(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.15),
                    radius: 0.85,
                    stops: <double>[0.0, 0.56, 1.0],
                    colors: <Color>[
                      Color(0xFF3B2378),
                      Color(0xFF241152),
                      Color(0xFF160936),
                    ],
                  ),
                ),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _GalaxyDialStarsPainter(isBreak: isBreak),
                  ),
                ),
              ),
            ),
          ),
          // Outer cosmic orbital progress ring & glowing tip orb.
          Positioned.fill(
            child: CustomPaint(
              painter: _PomodoroRingPainter(
                progress: _timer.progress,
                isBreak: isBreak,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isBreak
                            ? const Color(0xFF22D3EE).withValues(alpha: 0.22)
                            : const Color(0xFFF5B041).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isBreak
                              ? const Color(0xFF22D3EE).withValues(alpha: 0.38)
                              : const Color(0xFFF5B041).withValues(alpha: 0.38),
                        ),
                      ),
                      child: Text(
                        isBreak ? 'Break' : 'Focus',
                        style: AppTypography.caption(
                          color: isBreak
                              ? const Color(0xFFA5F3FC)
                              : const Color(0xFFFDE68A),
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _timer.formattedTime,
                      style: AppTypography.statNumber(
                        color: Colors.white,
                        fontSize: 42,
                      ).copyWith(
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GalaxyStarSpec {
  const _GalaxyStarSpec(
    this.dx,
    this.dy,
    this.radius,
    this.alpha, {
    this.isGold = false,
    this.isSparkle = false,
  });

  final double dx;
  final double dy;
  final double radius;
  final double alpha;
  final bool isGold;
  final bool isSparkle;
}

class _GalaxyDialStarsPainter extends CustomPainter {
  const _GalaxyDialStarsPainter({required this.isBreak});

  final bool isBreak;

  static const List<_GalaxyStarSpec> _stars = <_GalaxyStarSpec>[
    _GalaxyStarSpec(0.30, 0.22, 3.2, 0.72, isGold: true, isSparkle: true),
    _GalaxyStarSpec(0.70, 0.24, 3.5, 0.76, isSparkle: true),
    _GalaxyStarSpec(0.50, 0.16, 1.3, 0.56),
    _GalaxyStarSpec(0.21, 0.38, 1.5, 0.54, isGold: true),
    _GalaxyStarSpec(0.79, 0.39, 1.4, 0.58),
    _GalaxyStarSpec(0.18, 0.55, 2.7, 0.62, isSparkle: true),
    _GalaxyStarSpec(0.82, 0.57, 2.9, 0.64, isGold: true, isSparkle: true),
    _GalaxyStarSpec(0.26, 0.72, 1.4, 0.55),
    _GalaxyStarSpec(0.74, 0.73, 1.5, 0.56, isGold: true),
    _GalaxyStarSpec(0.41, 0.80, 3.1, 0.66, isSparkle: true),
    _GalaxyStarSpec(0.61, 0.82, 1.4, 0.52),
    _GalaxyStarSpec(0.51, 0.86, 2.5, 0.58, isGold: true, isSparkle: true),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle inner nebula glow behind the center digits.
    final Offset nebulaCenter = Offset(size.width * 0.5, size.height * 0.44);
    final double nebulaRadius = size.shortestSide * 0.48;
    final Color nebulaTint = isBreak
        ? const Color(0xFF22D3EE)
        : const Color(0xFF9F5FF3);
    canvas.drawCircle(
      nebulaCenter,
      nebulaRadius,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            nebulaTint.withValues(alpha: 0.18),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: nebulaCenter, radius: nebulaRadius),
        ),
    );

    for (final _GalaxyStarSpec star in _stars) {
      final Offset center = Offset(size.width * star.dx, size.height * star.dy);
      final Color starColor =
          (star.isGold ? const Color(0xFFFDE68A) : Colors.white).withValues(
            alpha: star.alpha,
          );
      final Paint paint = Paint()
        ..color = starColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      if (star.isSparkle) {
        _drawFourPointSparkle(canvas, center, star.radius, paint);
      } else {
        canvas.drawCircle(center, star.radius, paint);
      }
    }
  }

  void _drawFourPointSparkle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    final double inner = radius * 0.26;
    final Path path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner * 0.35,
        center.dy - inner * 0.35,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner * 0.35,
        center.dy + inner * 0.35,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.35,
        center.dy + inner * 0.35,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.35,
        center.dy - inner * 0.35,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GalaxyDialStarsPainter oldDelegate) {
    return oldDelegate.isBreak != isBreak;
  }
}

class _PomodoroRingPainter extends CustomPainter {
  const _PomodoroRingPainter({
    required this.progress,
    required this.isBreak,
  });

  final double progress;
  final bool isBreak;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = (size.shortestSide * 0.5) - 18;
    final Rect arcRect = Rect.fromCircle(center: center, radius: radius);

    // Subtle translucent track over the dark galaxy orb perimeter.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..isAntiAlias = true,
    );

    final double clampedProgress = progress.clamp(0.0, 1.0);
    if (clampedProgress <= 0) return;

    final double sweepAngle = math.pi * 2 * clampedProgress;

    // Slight negative phase shift keeps the rounded start cap at 12 o'clock
    // pure startColor with no seam wrap.
    final SweepGradient gradient = SweepGradient(
      startAngle: 0.0,
      endAngle: math.pi * 2,
      transform: const GradientRotation(-math.pi / 2 - 0.16),
      stops: const <double>[0.0, 0.05, 0.50, 0.95, 1.0],
      colors: isBreak
          ? const <Color>[
              Color(0xFF06B6D4),
              Color(0xFF06B6D4),
              Color(0xFF38BDF8),
              Color(0xFFA5F3FC),
              Color(0xFF06B6D4),
            ]
          : const <Color>[
              Color(0xFF8B5CF6),
              Color(0xFF8B5CF6),
              Color(0xFFEC4899),
              Color(0xFFF5B041),
              Color(0xFF8B5CF6),
            ],
    );

    // Soft bloom behind the active sweep arc.
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      sweepAngle,
      false,
      Paint()
        ..shader = gradient.createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    // Vibrant cosmic sweep arc.
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      sweepAngle,
      false,
      Paint()
        ..shader = gradient.createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    // Bright glowing star-orb dot at the leading tip of the progress arc.
    final double tipAngle = -math.pi / 2 + sweepAngle;
    final Offset tipCenter = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );
    final Color orbGlowColor = isBreak
        ? const Color(0xFFA5F3FC)
        : const Color(0xFFFDE68A);

    canvas.drawCircle(
      tipCenter,
      11.0,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            orbGlowColor.withValues(alpha: 0.85),
            orbGlowColor.withValues(alpha: 0.24),
            Colors.transparent,
          ],
          stops: const <double>[0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: tipCenter, radius: 11.0)),
    );
    canvas.drawCircle(
      tipCenter,
      4.5,
      Paint()
        ..color = orbGlowColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      tipCenter,
      2.4,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _PomodoroRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isBreak != isBreak;
  }
}

enum _DisabledReminder { instance }
