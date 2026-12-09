import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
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
    final Future<StudyInsights> request = widget.repository
        .fetchStudyInsights();
    setState(() => _insights = request);
    await request;
  }

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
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
                            'Progress insights',
                            style: AppTypography.screenTitle(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Daily review rhythm & subject mastery',
                            style: AppTypography.screenSubtitle(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _refresh,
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
                child: FutureBuilder<StudyInsights>(
                  future: _insights,
                  builder:
                      (
                        BuildContext context,
                        AsyncSnapshot<StudyInsights> snapshot,
                      ) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          );
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: CosmicCard(
                                showBackPlate: false,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(
                                      Icons.insights_outlined,
                                      color: AppColors.destructiveRed,
                                      size: 36,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Could not load progress insights.',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.body(),
                                    ),
                                    const SizedBox(height: 16),
                                    FilledButton(
                                      onPressed: _refresh,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.cosmicViolet,
                                      ),
                                      child: const Text('Try again'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }
                        final StudyInsights insights = snapshot.data!;
                        return RefreshIndicator(
                          onRefresh: _refresh,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                            children: <Widget>[
                              CosmicEntrance(
                                index: 0,
                                child: _section(
                                  title: 'Recent study activity',
                                  subtitle:
                                      'Cards reviewed each day · last 14 days',
                                  icon: Icons.bar_chart_rounded,
                                  iconColor: AppColors.cosmicViolet,
                                  iconBg: AppColors.softLavender,
                                  showBackPlate: true,
                                  child: _activity(insights.recentActivity),
                                ),
                              ),
                              const SizedBox(height: 16),
                              CosmicEntrance(
                                index: 1,
                                child: _section(
                                  title: 'Progress by subject',
                                  subtitle:
                                      'Mastery reflects each card’s latest saved result.',
                                  icon: Icons.auto_graph_rounded,
                                  iconColor: const Color(0xFF0891B2),
                                  iconBg: const Color(0xFFE0FAFE),
                                  child: _subjects(insights.subjects),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required String subtitle,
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: AppTypography.sectionTitle()),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTypography.caption()),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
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
      (int index) => DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: 13 - index)),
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
      return Text(
        'Your daily review activity will appear here after you study.',
        style: AppTypography.bodyMuted(),
      );
    }
    return Column(
      children: days.map((DateTime day) {
        final int count = byDay[_dayKey(day)]?.cardsReviewed ?? 0;
        final int minutes = byDay[_dayKey(day)]?.focusMinutes ?? 0;
        final double progress = (count == 0 || maximum == 0)
            ? 0
            : count / maximum;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 48,
                child: Text(
                  '${day.month}/${day.day}',
                  style: AppTypography.caption(),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: AppColors.softLavender,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.cosmicVioletLight,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 88,
                child: Text(
                  '$count cards · $minutes min',
                  textAlign: TextAlign.end,
                  style: AppTypography.caption(
                    color: AppColors.deepPlum,
                  ).copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _subjects(List<SubjectStudyInsight> subjects) {
    if (subjects.isEmpty) {
      return Text(
        'Create a deck to see subject progress here.',
        style: AppTypography.bodyMuted(),
      );
    }
    return Column(
      children: subjects.map((SubjectStudyInsight subject) {
        final int percent = (subject.mastery * 100).round();
        final Color barColor = percent >= 75
            ? AppColors.positiveMint
            : percent >= 40
            ? AppColors.brightAqua
            : AppColors.warmGold;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      subject.subjectName,
                      style: AppTypography.cardTitle(),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: barColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$percent% mastered',
                      style: AppTypography.caption(
                        color: AppColors.deepPlum,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: subject.mastery,
                  minHeight: 10,
                  backgroundColor: AppColors.softLavender,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${subject.reviewedCards} of ${subject.totalCards} cards reviewed',
                style: AppTypography.caption().copyWith(fontSize: 11.5),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
}
