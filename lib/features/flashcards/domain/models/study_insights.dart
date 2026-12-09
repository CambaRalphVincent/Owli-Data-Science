class StudyDayInsight {
  final String dayKey;
  final int cardsReviewed;
  final int focusMinutes;

  const StudyDayInsight({
    required this.dayKey,
    required this.cardsReviewed,
    required this.focusMinutes,
  });

  DateTime get date => DateTime(
        int.parse(dayKey.substring(0, 4)),
        int.parse(dayKey.substring(4, 6)),
        int.parse(dayKey.substring(6, 8)),
      );
}

class SubjectStudyInsight {
  final String subjectName;
  final int totalCards;
  final int reviewedCards;
  final int masteredCards;

  const SubjectStudyInsight({
    required this.subjectName,
    required this.totalCards,
    required this.reviewedCards,
    required this.masteredCards,
  });

  double get mastery => totalCards == 0 ? 0 : masteredCards / totalCards;
}

class StudyInsights {
  final List<StudyDayInsight> recentActivity;
  final List<SubjectStudyInsight> subjects;

  const StudyInsights({
    required this.recentActivity,
    required this.subjects,
  });
}
