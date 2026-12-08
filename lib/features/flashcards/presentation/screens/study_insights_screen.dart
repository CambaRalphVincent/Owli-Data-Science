import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cosmic_background.dart';
import '../../domain/models/study_insights.dart';
import '../../domain/repositories/study_repository.dart';

class StudyInsightsScreen extends StatefulWidget {
  const StudyInsightsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<StudyInsightsScreen> createState() => _StudyInsightsScreenState();
}

class _StudyInsightsScreenState extends State<StudyInsightsScreen> {
  late Future<StudyInsights> _insights;

  @override
  void initState() {
    super.initState();
    _insights = widget.repository.fetchStudyInsights();
  }

  Future<void> _refresh() async {
    final Future<StudyInsights> request = widget.repository.fetchStudyInsights();
    setState(() => _insights = request);
    await request;
  }

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Progress insights'),
        ),
        body: SafeArea(
          child: FutureBuilder<StudyInsights>(
            future: _insights,
            builder: (BuildContext context, AsyncSnapshot<StudyInsights> snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text('Could not load progress insights.'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _refresh, child: const Text('Try again')),
                      ],
                    ),
                  ),
                );
              }
              final StudyInsights insights = snapshot.data!;
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: <Widget>[
                    _section(
                      title: 'Recent study activity',
                      subtitle: 'Cards reviewed each day · last 14 days',
                      child: _activity(insights.recentActivity),
                    ),
                    const SizedBox(height: 16),
                    _section(
                      title: 'Progress by subject',
                      subtitle: 'Mastery reflects each card’s latest saved result.',
                      child: _subjects(insights.subjects),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _section({required String title, required String subtitle, required Widget child}) {
    return Card(
      color: AppColors.cardSurface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: const TextStyle(color: AppColors.deepPlum, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppColors.mutedPlum, fontSize: 12)),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }

  Widget _activity(List<StudyDayInsight> records) {
    final DateTime today = DateTime.now();
    final Map<String, StudyDayInsight> byDay = <String, StudyDayInsight>{
      for (final StudyDayInsight item in records) item.dayKey: item,
    };
    final List<DateTime> days = List<DateTime>.generate(
      14,
      (int index) => DateTime(today.year, today.month, today.day).subtract(Duration(days: 13 - index)),
    );
    final int maximum = days.fold<int>(0, (int max, DateTime day) {
      final String key = _dayKey(day);
      final int count = byDay[key]?.cardsReviewed ?? 0;
      return count > max ? count : max;
    });
    final bool hasAnyActivity = days.any((DateTime day) {
      final StudyDayInsight? item = byDay[_dayKey(day)];
      return item != null && (item.cardsReviewed > 0 || item.focusMinutes > 0);
    });
    if (!hasAnyActivity) {
      return const Text('Your daily review activity will appear here after you study.', style: TextStyle(color: AppColors.mutedPlum));
    }
    return Column(
      children: days.map((DateTime day) {
        final int count = byDay[_dayKey(day)]?.cardsReviewed ?? 0;
        final int minutes = byDay[_dayKey(day)]?.focusMinutes ?? 0;
        final double progress = count == 0 ? 0 : count / maximum;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: <Widget>[
              SizedBox(width: 52, child: Text('${day.month}/${day.day}', style: const TextStyle(color: AppColors.mutedPlum, fontSize: 12))),
              Expanded(child: LinearProgressIndicator(value: progress, minHeight: 9)),
              const SizedBox(width: 10),
              SizedBox(width: 82, child: Text('$count cards · $minutes min', textAlign: TextAlign.end, style: const TextStyle(color: AppColors.deepPlum, fontSize: 11, fontWeight: FontWeight.w600))),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _subjects(List<SubjectStudyInsight> subjects) {
    if (subjects.isEmpty) {
      return const Text('Create a deck to see subject progress here.', style: TextStyle(color: AppColors.mutedPlum));
    }
    return Column(
      children: subjects.map((SubjectStudyInsight subject) {
        final int percent = (subject.mastery * 100).round();
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: Text(subject.subjectName, style: const TextStyle(color: AppColors.deepPlum, fontWeight: FontWeight.w700))),
                  Text('$percent% mastered', style: const TextStyle(color: AppColors.mutedPlum, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 5),
              LinearProgressIndicator(value: subject.mastery),
              const SizedBox(height: 4),
              Text('${subject.reviewedCards} of ${subject.totalCards} cards reviewed', style: const TextStyle(color: AppColors.mutedPlum, fontSize: 11)),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _dayKey(DateTime date) =>
      date.year.toString().padLeft(4, '0') +
      date.month.toString().padLeft(2, '0') +
      date.day.toString().padLeft(2, '0');
}
