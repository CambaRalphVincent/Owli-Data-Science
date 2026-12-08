import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cosmic_background.dart';
import '../../data/services/study_reminder_service.dart';
import '../../data/repositories/study_group_repository.dart';
import '../../domain/models/study_streak.dart';
import '../../domain/models/study_goal.dart';
import '../../domain/repositories/study_repository.dart';
import 'study_insights_screen.dart';
import 'study_calendar_screen.dart';
import 'study_groups_screen.dart';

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
      final values = await Future.wait<Object>(<Future<Object>>[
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
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            AlertDialog(
              title: const Text('Weekly study goals'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: cardsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Cards reviewed (0 to disable)',
                    ),
                  ),
                  TextField(
                    controller: minutesController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Focus minutes (0 to disable)',
                    ),
                  ),
                  if (validationError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        validationError!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final int? cards = int.tryParse(cardsController.text.trim());
                    final int? minutes = int.tryParse(minutesController.text.trim());
                    if (cards == null || minutes == null ||
                        cards < 0 || cards > 5000 ||
                        minutes < 0 || minutes > 3000 ||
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
                  child: const Text('Save goals'),
                ),
              ],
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Weekly goals saved.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save weekly goals. Try again.')),
      );
    }
  }

  Widget _weeklyGoalProgress({
    required String label,
    required int current,
    required int target,
    required String unit,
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
              Text(label, style: const TextStyle(color: AppColors.deepPlum)),
              Text(
                disabled ? 'Off' : '$current / $target $unit',
                style: const TextStyle(
                  color: AppColors.mutedPlum,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: progress),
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(wasFocus
            ? 'Focus complete. Your study time and streak were saved.'
            : 'Break complete. Ready for another focus session?'),
      ),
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
    final bool scheduled =
        await StudyReminderService.instance.scheduleDailyReminder(selected);
    if (!mounted) return;
    if (scheduled) {
      setState(() => _reminderTime = selected);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily study reminder enabled.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allow notifications in system settings to enable reminders.'),
        ),
      );
    }
  }

  String get _clock {
    final int minutes = _remainingSeconds ~/ 60;
    final int seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Study tools'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: <Widget>[
              _sectionCard(
                title: 'Study streak',
                child: _loading
                    ? const LinearProgressIndicator()
                    : Row(
                        children: <Widget>[
                          Expanded(child: _stat('Current', '${_streak.currentDays} days')),
                          Expanded(child: _stat('Longest', '${_streak.longestDays} days')),
                          Expanded(child: _stat('Study days', '${_streak.totalStudyDays}')),
                        ],
                      ),
              ),
              const SizedBox(height: 16),
              _sectionCard(
                title: 'Weekly goals & achievements',
                child: _loading
                    ? const LinearProgressIndicator()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _weeklyGoalProgress(
                            label: 'Cards reviewed',
                            current: _streak.weeklyCardsReviewed,
                            target: _goal.weeklyCardTarget,
                            unit: 'cards',
                          ),
                          _weeklyGoalProgress(
                            label: 'Focus time',
                            current: _streak.weeklyFocusMinutes,
                            target: _goal.weeklyFocusMinuteTarget,
                            unit: 'min',
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _editWeeklyGoals,
                              icon: const Icon(Icons.flag_outlined),
                              label: const Text('Edit weekly goals'),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Badges',
                            style: TextStyle(
                              color: AppColors.deepPlum,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _streak.achievements().map(
                              (StudyAchievement achievement) => Tooltip(
                                message: achievement.detail,
                                child: Chip(
                                  avatar: Icon(
                                    achievement.unlocked
                                        ? Icons.workspace_premium_rounded
                                        : Icons.lock_outline_rounded,
                                    size: 18,
                                    color: achievement.unlocked
                                        ? AppColors.warmCreamForeground
                                        : AppColors.mutedPlum,
                                  ),
                                  label: Text(achievement.title),
                                  backgroundColor: achievement.unlocked
                                      ? AppColors.warmCream
                                      : AppColors.softLavender,
                                ),
                              ),
                            ).toList(),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 16),
              _sectionCard(
                title: 'Study groups',
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => StudyGroupsScreen(
                          repository: StudyGroupRepository(),
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.groups_outlined),
                    label: const Text('Open groups and task boards'),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _sectionCard(
                title: 'Progress insights',
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            StudyInsightsScreen(repository: widget.repository),
                      ),
                    ),
                    icon: const Icon(Icons.insights_outlined),
                    label: const Text('View study history'),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _sectionCard(
                title: 'Study calendar',
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            StudyCalendarScreen(repository: widget.repository),
                      ),
                    ),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Open study calendar'),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _sectionCard(
                title: _isBreak ? 'Break timer' : 'Pomodoro focus',
                child: Column(
                  children: <Widget>[
                    Text(
                      _clock,
                      style: const TextStyle(
                        color: AppColors.deepPlum,
                        fontSize: 56,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _focusPresets.map((int value) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text('Focus $value min'),
                            selected: _focusMinutes == value,
                            onSelected: _running ? null : (_) => _setPresets(focus: value),
                          ),
                        );
                      }).toList(),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _breakPresets.map((int value) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text('Break $value min'),
                            selected: _breakMinutes == value,
                            onSelected: _running ? null : (_) => _setPresets(rest: value),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: _running ? _pause : _start,
                          icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                          label: Text(_running ? 'Pause' : 'Start'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: _reset,
                          icon: const Icon(Icons.restart_alt),
                          label: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isBreak
                          ? 'Choose a break, then start when you are ready.'
                          : 'Completed focus blocks add minutes to your study history.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.mutedPlum),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _sectionCard(
                title: 'Daily study reminder',
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind me to study'),
                  subtitle: Text(
                    _reminderTime == null
                        ? 'Off'
                        : 'Every day at ${_reminderTime!.format(context)}',
                  ),
                  value: _reminderTime != null,
                  onChanged: (_) => _toggleReminder(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Card(
      color: AppColors.cardSurface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                color: AppColors.deepPlum,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  Widget _stat(String title, String value) {
    return Column(
      children: <Widget>[
        Text(value, style: const TextStyle(color: AppColors.deepPlum, fontWeight: FontWeight.w800)),
        Text(title, style: const TextStyle(color: AppColors.mutedPlum, fontSize: 12)),
      ],
    );
  }
}

enum _DisabledReminder { instance }
