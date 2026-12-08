import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';

enum AccountExportFormat { json, csv }

class AccountDataExportService {
  AccountDataExportService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Future<bool> export(AccountExportFormat format) async {
    final User? user = _auth.currentUser;
    if (user == null) throw StateError('Sign in to export your data.');
    final String uid = user.uid;

    final DocumentSnapshot<Map<String, dynamic>> profile =
        await _db.collection('users').doc(uid).get(
              const GetOptions(source: Source.server),
            );
    final List<Map<String, Object?>> subjects = await _readCollection(
      _db.collection('subjects').where('ownerId', isEqualTo: uid),
    );
    final List<Map<String, Object?>> notes = await _readCollection(
      _db.collection('notes').where('ownerId', isEqualTo: uid),
    );
    final List<Map<String, Object?>> decks = await _readCollection(
      _db.collection('decks').where('ownerId', isEqualTo: uid),
    );
    final QuerySnapshot<Map<String, dynamic>> groupSnapshot = await _db
        .collection('studyGroups')
        .where('memberIds', arrayContains: uid)
        .get(const GetOptions(source: Source.server));
    final List<Map<String, Object?>> studyGroups = await Future.wait(
      groupSnapshot.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> group) async {
        return <String, Object?>{
          'id': group.id,
          ..._normalize(group.data()),
          'members': await _readCollection(group.reference.collection('members')),
          'tasks': await _readCollection(group.reference.collection('tasks')),
        };
      }),
    );

    final List<Map<String, Object?>> deckArchive = <Map<String, Object?>>[];
    for (final Map<String, Object?> deck in decks) {
      final String deckId = deck['id']! as String;
      final List<Map<String, Object?>> cards = await _readCollection(
        _db.collection('decks').doc(deckId).collection('cards'),
      );
      deckArchive.add(<String, Object?>{...deck, 'cards': cards});
    }

    final Map<String, Object?> archive = <String, Object?>{
      'formatVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'profile': profile.exists
          ? _normalize(profile.data() ?? <String, dynamic>{})
          : <String, Object?>{
              'uid': uid,
              'email': user.email,
              'displayName': user.displayName,
            },
      'subjects': subjects,
      'notes': notes,
      'decks': deckArchive,
      'studyGroups': studyGroups,
      'progress': await _readCollection(
        _db.collection('progress').where('userId', isEqualTo: uid),
      ),
      'studyDays': await _readCollection(
        _db.collection('users').doc(uid).collection('studyDays'),
      ),
      'studySettings': await _readCollection(
        _db.collection('users').doc(uid).collection('studySettings'),
      ),
    };

    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during the export.');
    }

    final String extension =
        format == AccountExportFormat.json ? 'json' : 'csv';
    final String content = format == AccountExportFormat.json
        ? const JsonEncoder.withIndent('  ').convert(archive)
        : _toCsv(archive);
    final Uri? destination = await FilePicker.saveFile(
      fileName: 'owli-data-export.$extension',
      bytes: Uint8List.fromList(utf8.encode(content)),
      mimeType: format == AccountExportFormat.json
          ? 'application/json'
          : 'text/csv',
      type: FileType.custom,
      allowedExtensions: <String>[extension],
      dialogTitle: 'Save Owli data export',
    );
    return destination != null;
  }

  Future<List<Map<String, Object?>>> _readCollection(
    Query<Map<String, dynamic>> query,
  ) async {
    final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
    Query<Map<String, dynamic>> nextQuery = query;
    while (true) {
      final QuerySnapshot<Map<String, dynamic>> page = await nextQuery
          .limit(400)
          .get(const GetOptions(source: Source.server));
      rows.addAll(
        page.docs.map(
          (QueryDocumentSnapshot<Map<String, dynamic>> document) =>
              <String, Object?>{
                'id': document.id,
                ..._normalize(document.data()),
              },
        ),
      );
      if (page.docs.length < 400) return rows;
      nextQuery = nextQuery.startAfterDocument(page.docs.last);
    }
  }

  Map<String, Object?> _normalize(Map<String, dynamic> data) {
    return data.map(
      (String key, dynamic value) => MapEntry<String, Object?>(
        key,
        _normalizeValue(value),
      ),
    );
  }

  Object? _normalizeValue(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
    if (value is DocumentReference<Object?>) return value.path;
    if (value is Map) {
      return value.map(
        (Object? key, Object? nested) =>
            MapEntry<String, Object?>(key.toString(), _normalizeValue(nested)),
      );
    }
    if (value is Iterable) {
      return value.map(_normalizeValue).toList(growable: false);
    }
    return value;
  }

  String _toCsv(Map<String, Object?> archive) {
    final StringBuffer csv = StringBuffer('collection,id,data_json\r\n');
    void addRows(String collection, Object? value) {
      if (value is! List) return;
      for (final Object? raw in value) {
        if (raw is! Map) continue;
        final Map<String, Object?> row = raw.cast<String, Object?>();
        final String id = row['id']?.toString() ?? '';
        csv
          ..write(_csvCell(collection))
          ..write(',')
          ..write(_csvCell(id))
          ..write(',')
          ..write(_csvCell(jsonEncode(row)))
          ..write('\r\n');
      }
    }

    csv
      ..write(_csvCell('profile'))
      ..write(',')
      ..write(_csvCell('profile'))
      ..write(',')
      ..write(_csvCell(jsonEncode(archive['profile'])))
      ..write('\r\n');
    addRows('subjects', archive['subjects']);
    addRows('notes', archive['notes']);
    addRows('decks', archive['decks']);
    addRows('studyGroups', archive['studyGroups']);
    addRows('progress', archive['progress']);
    addRows('studyDays', archive['studyDays']);
    addRows('studySettings', archive['studySettings']);
    return csv.toString();
  }

  String _csvCell(String value) =>
      '"${value.replaceAll('"', '""')}"';
}
