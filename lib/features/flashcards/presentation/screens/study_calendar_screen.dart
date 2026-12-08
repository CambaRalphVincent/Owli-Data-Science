import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cosmic_background.dart';
import '../../data/services/study_calendar_service.dart';
import '../../data/services/study_reminder_service.dart';
import '../../domain/models/deck.dart';
import '../../domain/models/study_insights.dart';
import '../../domain/models/study_progress.dart';
import '../../domain/repositories/study_repository.dart';

class StudyCalendarScreen extends StatefulWidget {
  const StudyCalendarScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<StudyCalendarScreen> createState() => _StudyCalendarScreenState();
}

class _StudyCalendarScreenState extends State<StudyCalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = DateTime.now();
  Map<String, int> _due = <String, int>{};
  Map<String, StudyDayInsight> _activity = <String, StudyDayInsight>{};
  List<ScheduledStudySession> _sessions = <ScheduledStudySession>[];
  TimeOfDay? _reminder;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _key(DateTime date) => date.year.toString().padLeft(4, '0') +
      date.month.toString().padLeft(2, '0') +
      date.day.toString().padLeft(2, '0');

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final values = await Future.wait<Object>(<Future<Object>>[
        widget.repository.fetchDecks(),
        widget.repository.fetchStudyInsights(),
        StudyCalendarService.instance.loadSessions(),
        StudyReminderService.instance.loadDailyReminder().then<Object>(
          (TimeOfDay? value) => value ?? _NoReminder.instance,
        ),
      ]);
      final decks = values[0] as List<Deck>;
      final insights = values[1] as StudyInsights;
      final sessions = values[2] as List<ScheduledStudySession>;
      final Object reminderValue = values[3];
      final Map<String, int> due = <String, int>{};
      for (final Deck deck in decks) {
        final List<StudyProgress> records =
            await widget.repository.fetchProgress(deckId: deck.id);
        for (final StudyProgress record in records) {
          final DateTime now = DateTime.now();
          DateTime date = (record.nextReviewAt ?? now).toLocal();
          if (!date.isAfter(now)) {
            date = DateTime(now.year, now.month, now.day);
          }
          final String key = _key(date);
          due[key] = (due[key] ?? 0) + 1;
        }
      }
      if (!mounted) return;
      setState(() {
        _due = due;
        _activity = <String, StudyDayInsight>{
          for (final StudyDayInsight item in insights.recentActivity)
            item.dayKey: item,
        };
        _sessions = sessions;
        _reminder = reminderValue is TimeOfDay ? reminderValue : null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load the calendar. Check your connection and retry.';
      });
    }
  }

  Future<void> _addSession() async {
    final DateTime now = DateTime.now();
    final DateTime initial = _selected.isBefore(DateTime(now.year, now.month, now.day))
        ? now
        : _selected;
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 16, minute: 0),
    );
    if (time == null || !mounted) return;
    final DateTime start = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (start.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a time in the future.')),
      );
      return;
    }
    await StudyCalendarService.instance.scheduleSession(start);
    if (!mounted) return;
    setState(() {
      _selected = DateTime(date.year, date.month, date.day);
      _month = DateTime(date.year, date.month);
    });
    await _load();
  }

  List<ScheduledStudySession> get _sessionsForDay => _sessions
      .where((ScheduledStudySession item) => _sameDay(item.startsAt, _selected))
      .toList()
    ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  bool _hasReminder(DateTime day) {
    if (_reminder == null) return false;
    final DateTime now = DateTime.now();
    final DateTime target = DateTime(day.year, day.month, day.day);
    final DateTime today = DateTime(now.year, now.month, now.day);
    if (target.isBefore(today)) return false;
    if (_sameDay(day, now)) {
      return _reminder!.hour > now.hour ||
          (_reminder!.hour == now.hour && _reminder!.minute > now.minute);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => CosmicBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: const Text('Study calendar'),
            actions: <Widget>[
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(_error!),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _load, child: const Text('Try again')),
                        ],
                      ))
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: <Widget>[
                          _calendar(),
                          const SizedBox(height: 14),
                          _dayDetails(),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _addSession,
                            icon: const Icon(Icons.add_alarm_outlined),
                            label: const Text('Schedule a study session'),
                          ),
                          const Text(
                            'Scheduled sessions are stored on this device. Daily reminder notifications follow your reminder settings.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.mutedPlum, fontSize: 12),
                          ),
                        ],
                      ),
          ),
        ),
      );

  Widget _calendar() {
    final int offset = DateTime(_month.year, _month.month, 1).weekday - 1;
    final int count = DateTime(_month.year, _month.month + 1, 0).day;
    final String monthLabel = MaterialLocalizations.of(context).formatMonthYear(_month);
    return Card(
      color: AppColors.cardSurface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(Icons.chevron_left)),
                Expanded(child: Text(monthLabel, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.deepPlum, fontSize: 18, fontWeight: FontWeight.w800))),
                IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)), icon: const Icon(Icons.chevron_right)),
              ],
            ),
            Row(
              children: <Widget>[
                for (String day in <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(child: Center(child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text(day, style: TextStyle(color: AppColors.mutedPlum, fontWeight: FontWeight.w700)),
                  ))),
              ],
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: offset + count,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 0.85,
              ),
              itemBuilder: (BuildContext context, int index) {
                if (index < offset) return const SizedBox.shrink();
                final DateTime day = DateTime(_month.year, _month.month, index - offset + 1);
                final String key = _key(day);
                final int due = _due[key] ?? 0;
                final StudyDayInsight? activity = _activity[key];
                final bool hasSession = _sessions.any((item) => _sameDay(item.startsAt, day));
                final bool marked = due > 0 ||
                    (activity != null && activity.cardsReviewed > 0) ||
                    hasSession || _hasReminder(day);
                final bool selected = _sameDay(day, _selected);
                return Semantics(
                  button: true,
                  selected: selected,
                  label: MaterialLocalizations.of(context).formatMediumDate(day) +
                      (marked ? ', has study events' : ''),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _selected = day),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primaryPurple : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(day.day.toString(), style: TextStyle(
                            color: selected ? Colors.white : AppColors.deepPlum,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          )),
                          if (marked) Container(
                            margin: const EdgeInsets.only(top: 3),
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: selected ? Colors.white : AppColors.primaryPurple,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            const Text('Dots mark reviews, activity, sessions, or reminders.',
                style: TextStyle(color: AppColors.mutedPlum, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _dayDetails() {
    final String key = _key(_selected);
    final int due = _due[key] ?? 0;
    final StudyDayInsight? activity = _activity[key];
    final List<ScheduledStudySession> sessions = _sessionsForDay;
    final List<Widget> children = <Widget>[];
    if (due > 0) children.add(_event(Icons.style_outlined, due.toString() + ' cards due for review'));
    if (activity != null && (activity.cardsReviewed > 0 || activity.focusMinutes > 0)) {
      children.add(_event(Icons.check_circle_outline,
          activity.cardsReviewed.toString() + ' cards reviewed · ' +
              activity.focusMinutes.toString() + ' focus minutes'));
    }
    for (final ScheduledStudySession session in sessions) {
      children.add(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_available_outlined, color: AppColors.primaryPurple),
        title: Text('Study session · ' + MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(session.startsAt))),
        trailing: IconButton(
          tooltip: 'Remove session',
          onPressed: () async {
            await StudyCalendarService.instance.removeSession(session.id);
            if (mounted) setState(() => _sessions.removeWhere((item) => item.id == session.id));
          },
          icon: const Icon(Icons.close),
        ),
      ));
    }
    if (_hasReminder(_selected) && _reminder != null) {
      children.add(_event(Icons.notifications_active_outlined,
          'Daily reminder · ' + _reminder!.format(context)));
    }
    if (children.isEmpty) {
      children.add(const Text('Nothing scheduled or recorded for this day.',
          style: TextStyle(color: AppColors.mutedPlum)));
    }
    return Card(
      color: AppColors.cardSurface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(MaterialLocalizations.of(context).formatMediumDate(_selected),
                style: const TextStyle(color: AppColors.deepPlum, fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _event(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: <Widget>[
          Icon(icon, color: AppColors.primaryPurple, size: 21),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.deepPlum))),
        ]),
      );
}

enum _NoReminder { instance }
