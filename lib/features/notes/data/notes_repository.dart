import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/models/note_item.dart';

class NotesRepository {
  NotesRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Authentication required.');
    return uid;
  }

  List<String> _cleanTags(Iterable<String> tags) {
    final List<String> result = <String>[];
    for (final String tag in tags) {
      final String clean = tag.trim().toLowerCase();
      if (clean.isEmpty || result.contains(clean)) continue;
      if (clean.length > 30 || result.length == 10) {
        throw ArgumentError('Use up to 10 tags, each no longer than 30 characters.');
      }
      result.add(clean);
    }
    return List<String>.unmodifiable(result);
  }

  Future<List<SubjectItem>> fetchSubjects() async {
    final uid = _uid;
    final snapshot = await _db
        .collection('subjects')
        .where('ownerId', isEqualTo: uid)
        .get(const GetOptions(source: Source.server));
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during the operation.');
    }
    return List.unmodifiable(snapshot.docs.map((doc) => SubjectItem(
      id: doc.id,
      name: doc.data()['title'] as String? ?? '',
      colorIndex: doc.data()['color'] as int? ?? 0,
    )));
  }

  Future<List<NoteItem>> fetchNotes() async {
    final uid = _uid;
    final snapshot = await _db
        .collection('notes')
        .where('ownerId', isEqualTo: uid)
        .get(const GetOptions(source: Source.server));
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during the operation.');
    }
    final notes = snapshot.docs.map((doc) {
      final data = doc.data();
      final updatedAt = data['updatedAt'];
      final createdAt = data['createdAt'];
      return NoteItem(
        id: doc.id,
        subjectId: data['subjectId'] as String? ?? '',
        title: data['title'] as String? ?? '',
        body: data['content'] as String? ?? '',
        tags: ((data['tags'] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<String>()
            .toList(growable: false),
        isArchived: data['isArchived'] as bool? ?? false,
        deletedAt: (data['deletedAt'] is Timestamp)
            ? (data['deletedAt'] as Timestamp).toDate()
            : null,
        purgeAt: (data['purgeAt'] is Timestamp)
            ? (data['purgeAt'] as Timestamp).toDate()
            : null,
        updatedAt: (updatedAt is Timestamp
                ? updatedAt
                : createdAt is Timestamp
                    ? createdAt
                    : Timestamp.now())
            .toDate(),
      );
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(notes);
  }

  Stream<List<SubjectItem>> watchSubjects() {
    final uid = _uid;
    return _db
        .collection('subjects')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          if (_auth.currentUser?.uid != uid) {
            throw StateError('Authentication changed during the operation.');
          }
          return List.unmodifiable(snapshot.docs.map((doc) => SubjectItem(
            id: doc.id,
            name: doc.data()['title'] as String? ?? '',
            colorIndex: doc.data()['color'] as int? ?? 0,
          )));
        });
  }

  Stream<List<NoteItem>> watchNotes() {
    final uid = _uid;
    return _db
        .collection('notes')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          if (_auth.currentUser?.uid != uid) {
            throw StateError('Authentication changed during the operation.');
          }
          final notes = snapshot.docs.map((doc) {
            final data = doc.data();
            final updatedAt = data['updatedAt'];
            final createdAt = data['createdAt'];
            return NoteItem(
              id: doc.id,
              subjectId: data['subjectId'] as String? ?? '',
              title: data['title'] as String? ?? '',
              body: data['content'] as String? ?? '',
              tags: ((data['tags'] as List<dynamic>?) ?? const <dynamic>[])
                  .whereType<String>()
                  .toList(growable: false),
              isArchived: data['isArchived'] as bool? ?? false,
              deletedAt: data['deletedAt'] is Timestamp
                  ? (data['deletedAt'] as Timestamp).toDate()
                  : null,
              purgeAt: data['purgeAt'] is Timestamp
                  ? (data['purgeAt'] as Timestamp).toDate()
                  : null,
              updatedAt: (updatedAt is Timestamp
                      ? updatedAt
                      : createdAt is Timestamp
                          ? createdAt
                          : Timestamp.now())
                  .toDate(),
            );
          }).toList()
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return List.unmodifiable(notes);
        });
  }

  Future<SubjectItem> createSubject({
    required String name,
    required int colorIndex,
  }) async {
    final uid = _uid;
    final ref = await _db.collection('subjects').add({
      'ownerId': uid,
      'title': name.trim(),
      'color': colorIndex,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return SubjectItem(id: ref.id, name: name.trim(), colorIndex: colorIndex);
  }

  Future<void> updateSubject({
    required String subjectId,
    required String name,
    required int colorIndex,
  }) async {
    final uid = _uid;
    final ref = _db.collection('subjects').doc(subjectId);
    final snapshot = await ref.get(const GetOptions(source: Source.server));
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during the operation.');
    }
    if (!snapshot.exists || snapshot.data()?['ownerId'] != uid) {
      throw StateError('Subject not found or access denied.');
    }
    await ref.update({
      'title': name.trim(),
      'color': colorIndex,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteSubject(String subjectId) async {
    final uid = _uid;
    final notes = await _db
        .collection('notes')
        .where('ownerId', isEqualTo: uid)
        .where('subjectId', isEqualTo: subjectId)
        .limit(1)
        .get(const GetOptions(source: Source.server));
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during the operation.');
    }
    if (notes.docs.isNotEmpty) {
      throw StateError('Move or delete this subject\'s notes first.');
    }

    final ref = _db.collection('subjects').doc(subjectId);
    final subject = await ref.get(const GetOptions(source: Source.server));
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during the operation.');
    }
    if (!subject.exists || subject.data()?['ownerId'] != uid) {
      throw StateError('Subject not found or access denied.');
    }
    await ref.delete();
  }

  Future<String> createNote({
    required String subjectId,
    required String title,
    required String body,
    List<String> tags = const <String>[],
  }) async {
    final uid = _uid;
    final ref = await _db.collection('notes').add({
      'ownerId': uid,
      'subjectId': subjectId,
      'title': title.trim(),
      'content': body.trim(),
      'tags': _cleanTags(tags),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> updateNote({
    required String noteId,
    required String subjectId,
    required String title,
    required String body,
    List<String> tags = const <String>[],
  }) async {
    await _db.collection('notes').doc(noteId).update({
      'subjectId': subjectId,
      'title': title.trim(),
      'content': body.trim(),
      'tags': _cleanTags(tags),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> archiveNote({
    required String noteId,
    required bool archived,
  }) async {
    await _db.collection('notes').doc(noteId).update(<String, Object?>{
      'isArchived': archived,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<DateTime> moveNoteToTrash(String noteId) async {
    final DateTime purgeAt = DateTime.now().toUtc().add(
      const Duration(days: 30),
    );
    await _db.collection('notes').doc(noteId).update(<String, Object?>{
      'deletedAt': FieldValue.serverTimestamp(),
      'purgeAt': Timestamp.fromDate(purgeAt),
      'isArchived': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return purgeAt;
  }

  Future<void> restoreNote(String noteId) async {
    await _db.collection('notes').doc(noteId).update(<String, Object?>{
      'deletedAt': null,
      'purgeAt': null,
      'isArchived': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> purgeExpiredTrash() async {
    final String uid = _uid;
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _db
        .collection('notes')
        .where('ownerId', isEqualTo: uid)
        .get(const GetOptions(source: Source.server));
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during trash cleanup.');
    }
    final DateTime now = DateTime.now().toUtc();
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> expired =
        snapshot.docs.where((document) {
          final Object? purgeAt = document.data()['purgeAt'];
          return purgeAt is Timestamp && !purgeAt.toDate().isAfter(now);
        }).toList(growable: false);
    for (var offset = 0; offset < expired.length; offset += 400) {
      final WriteBatch batch = _db.batch();
      for (final document in expired.skip(offset).take(400)) {
        batch.delete(document.reference);
      }
      await batch.commit();
    }
  }

  Future<void> deleteNote(String noteId) =>
      _db.collection('notes').doc(noteId).delete();
}
