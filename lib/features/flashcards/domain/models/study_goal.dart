class StudyGoal {
  final int weeklyCardTarget;
  final int weeklyFocusMinuteTarget;

  const StudyGoal({
    required this.weeklyCardTarget,
    required this.weeklyFocusMinuteTarget,
  });

  static const StudyGoal defaults = StudyGoal(
    weeklyCardTarget: 75,
    weeklyFocusMinuteTarget: 120,
  );

  bool get hasAtLeastOneTarget =>
      weeklyCardTarget > 0 || weeklyFocusMinuteTarget > 0;
}
