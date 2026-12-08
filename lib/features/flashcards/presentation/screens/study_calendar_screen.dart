import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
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

  String _key(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<Object> values = await Future.wait<Object>(<Future<Object>>[
        widget.repository.fetchDecks(),
        widget.repository.fetchStudyInsights(),
        StudyCalendarService.instance.loadSessions(),
        StudyReminderService.instance.loadDailyReminder().then<Object>(
          (TimeOfDay? value) => value ?? _NoReminder.instance,
        ),
      ]);
      final List<Deck> decks = values[0] as List<Deck>;
      final StudyInsights insights = values[1] as StudyInsights;
      final List<ScheduledStudySession> sessions =
          values[2] as List<ScheduledStudySession>;
      final Object reminderValue = values[3];
      final Map<String, int> due = <String, int>{};
      for (final Deck deck in decks) {
        final List<StudyProgress> records = await widget.repository
            .fetchProgress(deckId: deck.id);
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
        _error =
            'Could not load the calendar. Check your connection and retry.';
      });
    }
  }

  Future<void> _addSession() async {
    final DateTime now = DateTime.now();
    final DateTime initial =
        _selected.isBefore(DateTime(now.year, now.month, now.day))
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
    final DateTime start = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (start.isBefore(DateTime.now())) {
      showCosmicSnackBar(
        context,
        'Choose a time in the future.',
        isError: true,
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

  List<ScheduledStudySession> get _sessionsForDay =>
      _sessions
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
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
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
                        Text(
                          'Study calendar',
                          style: AppTypography.screenTitle(),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Due reviews & planned sessions',
                          style: AppTypography.screenSubtitle(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: _load,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cardSurface,
                      foregroundColor: AppColors.cosmicViolet,
                      fixedSize: const Size(44, 44),
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 22),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: CosmicCard(
                          showBackPlate: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.cloud_off_rounded,
                                color: AppColors.destructiveRed,
                                size: 36,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: AppTypography.body(),
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: _load,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.cosmicViolet,
                                ),
                                child: const Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        CosmicEntrance(index: 0, child: _calendar()),
                        const SizedBox(height: 16),
                        CosmicEntrance(index: 1, child: _dayDetails()),
                        const SizedBox(height: 14),
                        CosmicEntrance(
                          index: 2,
                          child: OutlinedButton.icon(
                            onPressed: _addSession,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.cardSurface,
                              foregroundColor: AppColors.cosmicViolet,
                              side: const BorderSide(
                                color: AppColors.lavenderBorder,
                              ),
                              minimumSize: const Size(double.infinity, 54),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.add_alarm_outlined,
                              color: AppColors.warmGold,
                            ),
                            label: Text(
                              'Schedule a study session',
                              style: AppTypography.cardTitle(
                                color: AppColors.cosmicViolet,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Scheduled sessions are stored on this device. Daily reminder notifications follow your reminder settings.',
                          textAlign: TextAlign.center,
                          style: AppTypography.caption(
                            color: AppColors.moonLavender.withValues(
                              alpha: 0.88,
                            ),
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

  Widget _calendar() {
    final int offset = DateTime(_month.year, _month.month, 1).weekday - 1;
    final int count = DateTime(_month.year, _month.month + 1, 0).day;
    final String monthLabel = MaterialLocalizations.of(
      context,
    ).formatMonthYear(_month);
    return CosmicCard(
      showBackPlate: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.softLavender,
                  foregroundColor: AppColors.cosmicViolet,
                ),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: AppTypography.sectionTitle(),
                ),
              ),
              IconButton(
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                ),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.softLavender,
                  foregroundColor: AppColors.cosmicViolet,
                ),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final String day in const <String>[
                'M',
                'T',
                'W',
                'T',
                'F',
                'S',
                'S',
              ])
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        day,
                        style: AppTypography.caption(
                          color: AppColors.mutedPlum,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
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
              final DateTime day = DateTime(
                _month.year,
                _month.month,
                index - offset + 1,
              );
              final String key = _key(day);
              final int due = _due[key] ?? 0;
              final StudyDayInsight? activity = _activity[key];
              final bool hasSession = _sessions.any(
                (ScheduledStudySession item) => _sameDay(item.startsAt, day),
              );
              final bool marked =
                  due > 0 ||
                  (activity != null && activity.cardsReviewed > 0) ||
                  hasSession ||
                  _hasReminder(day);
              final bool selected = _sameDay(day, _selected);
              final Color dotColor = selected
                  ? AppColors.warmGold
                  : hasSession
                  ? AppColors.brightAqua
                  : AppColors.cosmicViolet;
              return Semantics(
                button: true,
                selected: selected,
                label:
                    '${MaterialLocalizations.of(context).formatMediumDate(day)}'
                    '${marked ? ', has study events' : ''}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selected = day),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.cosmicViolet
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          '${day.day}',
                          style: AppTypography.body(
                            color: selected
                                ? Colors.white
                                : AppColors.deepPlum,
                          ).copyWith(
                            fontSize: 13.5,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        if (marked)
                          Container(
                            margin: const EdgeInsets.only(top: 3),
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: dotColor,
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
          const SizedBox(height: 8),
          Text(
            'Dots mark reviews, activity, sessions, or reminders.',
            style: AppTypography.caption().copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _dayDetails() {
    final String key = _key(_selected);
    final int due = _due[key] ?? 0;
    final StudyDayInsight? activity = _activity[key];
    final List<ScheduledStudySession> sessions = _sessionsForDay;
    final List<Widget> children = <Widget>[];
    if (due > 0) {
      children.add(
        _event(
          Icons.style_outlined,
          '$due cards due for review',
          accent: AppColors.cosmicViolet,
          tint: AppColors.softLavender,
        ),
      );
    }
    if (activity != null &&
        (activity.cardsReviewed > 0 || activity.focusMinutes > 0)) {
      children.add(
        _event(
          Icons.check_circle_outline,
          '${activity.cardsReviewed} cards reviewed · ${activity.focusMinutes} focus minutes',
          accent: AppColors.positiveMint,
          tint: const Color(0xFFEAFBF4),
        ),
      );
    }
    for (final ScheduledStudySession session in sessions) {
      final String formattedTime = MaterialLocalizations.of(
        context,
      ).formatTimeOfDay(TimeOfDay.fromDateTime(session.startsAt));
      children.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: Color(0xFFE0FAFE),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.event_available_outlined,
              color: Color(0xFF0891B2),
              size: 19,
            ),
          ),
          title: Text(
            'Study session · $formattedTime',
            style: AppTypography.body().copyWith(fontWeight: FontWeight.w700),
          ),
          trailing: IconButton(
            tooltip: 'Remove session',
            onPressed: () async {
              await StudyCalendarService.instance.removeSession(session.id);
              if (mounted) {
                setState(
                  () => _sessions.removeWhere(
                    (ScheduledStudySession item) => item.id == session.id,
                  ),
                );
              }
            },
            icon: const Icon(Icons.close_rounded, color: AppColors.mutedPlum),
          ),
        ),
      );
    }
    if (_hasReminder(_selected) && _reminder != null) {
      children.add(
        _event(
          Icons.notifications_active_outlined,
          'Daily reminder · ${_reminder!.format(context)}',
          accent: AppColors.warmGold,
          tint: AppColors.warmCream,
        ),
      );
    }
    if (children.isEmpty) {
      children.add(
        Text(
          'Nothing scheduled or recorded for this day.',
          style: AppTypography.bodyMuted(),
        ),
      );
    }
    return CosmicCard(
      showBackPlate: false,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            MaterialLocalizations.of(context).formatMediumDate(_selected),
            style: AppTypography.sectionTitle(),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _event(
    IconData icon,
    String text, {
    required Color accent,
    required Color tint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Icon(icon, color: accent, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body().copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

enum _NoReminder { instance }
