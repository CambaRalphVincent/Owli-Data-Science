import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ScheduledStudySession {
  final String id;
  final DateTime startsAt;

  const ScheduledStudySession({required this.id, required this.startsAt});
}

class StudyCalendarService {
  StudyCalendarService._();

  static final StudyCalendarService instance = StudyCalendarService._();
  static const String _sessionsKey = 'study_calendar_sessions';

  Future<List<ScheduledStudySession>> loadSessions() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final String? raw = preferences.getString(_sessionsKey);
    if (raw == null || raw.isEmpty) return const <ScheduledStudySession>[];

    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <ScheduledStudySession>[];
      final List<ScheduledStudySession> sessions = <ScheduledStudySession>[];
      for (final Object? item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final Object? id = item['id'];
        final Object? startsAt = item['startsAt'];
        if (id is! String || startsAt is! String) continue;
        final DateTime? parsed = DateTime.tryParse(startsAt);
        if (parsed == null) continue;
        sessions.add(ScheduledStudySession(id: id, startsAt: parsed));
      }
      sessions.sort((ScheduledStudySession a, ScheduledStudySession b) =>
          a.startsAt.compareTo(b.startsAt));
      return List<ScheduledStudySession>.unmodifiable(sessions);
    } on FormatException {
      return const <ScheduledStudySession>[];
    }
  }

  Future<void> scheduleSession(DateTime startsAt) async {
    if (startsAt.isBefore(DateTime.now())) {
      throw ArgumentError('A study session must be scheduled in the future.');
    }
    final List<ScheduledStudySession> sessions =
        List<ScheduledStudySession>.of(await loadSessions());
    final String id = DateTime.now().microsecondsSinceEpoch.toString();
    sessions.add(ScheduledStudySession(id: id, startsAt: startsAt));
    sessions.sort((ScheduledStudySession a, ScheduledStudySession b) =>
        a.startsAt.compareTo(b.startsAt));
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _sessionsKey,
      jsonEncode(sessions.map((ScheduledStudySession session) => <String, String>{
            'id': session.id,
            'startsAt': session.startsAt.toIso8601String(),
          }).toList()),
    );
  }

  Future<void> removeSession(String id) async {
    final List<ScheduledStudySession> sessions =
        List<ScheduledStudySession>.of(await loadSessions())
          ..removeWhere((ScheduledStudySession session) => session.id == id);
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _sessionsKey,
      jsonEncode(sessions.map((ScheduledStudySession session) => <String, String>{
            'id': session.id,
            'startsAt': session.startsAt.toIso8601String(),
          }).toList()),
    );
  }
}
