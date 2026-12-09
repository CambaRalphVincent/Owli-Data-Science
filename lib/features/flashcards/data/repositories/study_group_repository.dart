import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    required this.role,
  });

  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final String role;

  bool get canEditTasks => role == 'owner' || role == 'editor';
  bool get isOwner => role == 'owner';
}

enum StudyTaskStatus {
  todo('todo', 'To Do'),
  inProgress('inProgress', 'In Progress'),
  done('done', 'Done');

  const StudyTaskStatus(this.value, this.label);

  final String value;
  final String label;

  static StudyTaskStatus fromValue(Object? value) => switch (value) {
    'inProgress' => StudyTaskStatus.inProgress,
    'done' => StudyTaskStatus.done,
    _ => StudyTaskStatus.todo,
  };
}

class StudyGroupTask {
  const StudyGroupTask({
    required this.id,
    required this.title,
    required this.details,
    required this.status,
    required this.createdBy,
    this.assignedTo,
  });

  final String id;
  final String title;
  final String details;
  final StudyTaskStatus status;
  final String createdBy;
  final String? assignedTo;
}

class StudyGroupMember {
  const StudyGroupMember({
    required this.userId,
    required this.role,
  });

  final String userId;
  final String role;
}

/// Firebase repository for invite-code study groups and their task boards.
class StudyGroupRepository {
  StudyGroupRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid {
    final User? user = _auth.currentUser;
    if (user == null || !user.emailVerified) {
      throw StateError('Sign in with a verified account to use study groups.');
    }
    return user.uid;
  }

  static const GetOptions _server = GetOptions(source: Source.server);

  Future<String> createGroup(String name) async {
    final String uid = _uid;
    final String cleanName = name.trim();
    if (cleanName.isEmpty || cleanName.length > 60) {
      throw ArgumentError('Group names must be 1 to 60 characters long.');
    }

    const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final Random random = Random.secure();
    for (int attempt = 0; attempt < 5; attempt++) {
      final String code = List<String>.generate(
        8,
        (_) => alphabet[random.nextInt(alphabet.length)],
        growable: false,
      ).join();
      final DocumentReference<Map<String, dynamic>> group =
          _db.collection('studyGroups').doc(code);
      if ((await group.get(_server)).exists) continue;

      final WriteBatch batch = _db.batch();
      batch.set(group, <String, Object?>{
        'name': cleanName,
        'ownerId': uid,
        'memberIds': <String>[uid],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.set(group.collection('members').doc(uid), <String, Object?>{
        'userId': uid,
        'role': 'owner',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      return code;
    }
    throw StateError('Could not create a unique group code. Try again.');
  }

  Future<String> joinGroup(String code) async {
    final String uid = _uid;
    final String cleanCode = code.trim().toUpperCase();
    if (!RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(cleanCode)) {
      throw const FormatException('Enter a valid 8-character group code.');
    }

    final DocumentReference<Map<String, dynamic>> group =
        _db.collection('studyGroups').doc(cleanCode);
    final DocumentSnapshot<Map<String, dynamic>> snapshot =
        await group.get(_server);
    if (!snapshot.exists) throw StateError('No study group matches that code.');
    final List<dynamic> currentIds =
        snapshot.data()?['memberIds'] as List<dynamic>? ?? <dynamic>[];
    if (currentIds.contains(uid)) return cleanCode;
    if (currentIds.length >= 100) {
      throw StateError('This study group has reached its 100-member limit.');
    }

    final WriteBatch batch = _db.batch();
    batch.update(group, <String, Object?>{
      'memberIds': FieldValue.arrayUnion(<String>[uid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(group.collection('members').doc(uid), <String, Object?>{
      'userId': uid,
      'role': 'viewer',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return cleanCode;
  }

  Future<List<StudyGroup>> fetchMyGroups() async {
    final String uid = _uid;
    final QuerySnapshot<Map<String, dynamic>> groups = await _db
        .collection('studyGroups')
        .where('memberIds', arrayContains: uid)
        .get(_server);

    final List<StudyGroup> result = await Future.wait(
      groups.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> document) async {
        final DocumentSnapshot<Map<String, dynamic>> membership = await document
            .reference
            .collection('members')
            .doc(uid)
            .get(_server);
        final Map<String, dynamic> data = document.data();
        return StudyGroup(
          id: document.id,
          name: data['name'] as String? ?? 'Study group',
          ownerId: data['ownerId'] as String? ?? '',
          memberIds: (data['memberIds'] as List<dynamic>? ?? <dynamic>[])
              .whereType<String>()
              .toList(growable: false),
          role: membership.data()?['role'] as String? ?? 'viewer',
        );
      }),
    );
    return List<StudyGroup>.unmodifiable(result);
  }

  Future<List<StudyGroupMember>> fetchMembers(String groupId) async {
    _requireGroupId(groupId);
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _db
        .collection('studyGroups')
        .doc(groupId)
        .collection('members')
        .get(_server);
    return List<StudyGroupMember>.unmodifiable(
      snapshot.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
        final Map<String, dynamic> data = doc.data();
        return StudyGroupMember(
          userId: data['userId'] as String? ?? doc.id,
          role: data['role'] as String? ?? 'viewer',
        );
      }),
    );
  }

  Stream<List<StudyGroupTask>> watchTasks(String groupId) {
    _requireGroupId(groupId);
    _uid;
    return _db
        .collection('studyGroups')
        .doc(groupId)
        .collection('tasks')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return List<StudyGroupTask>.unmodifiable(
            snapshot.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
              final Map<String, dynamic> data = doc.data();
              return StudyGroupTask(
                id: doc.id,
                title: data['title'] as String? ?? '',
                details: data['details'] as String? ?? '',
                status: StudyTaskStatus.fromValue(data['status']),
                createdBy: data['createdBy'] as String? ?? '',
                assignedTo: data['assignedTo'] as String?,
              );
            }),
          );
        });
  }

  Future<void> createTask({
    required String groupId,
    required String title,
    String details = '',
    String? assignedTo,
  }) async {
    final String uid = _uid;
    _requireGroupId(groupId);
    final String cleanTitle = title.trim();
    final String cleanDetails = details.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 120 || cleanDetails.length > 1000) {
      throw ArgumentError('Enter a title up to 120 characters and details up to 1,000.');
    }
    final DocumentReference<Map<String, dynamic>> group =
        _db.collection('studyGroups').doc(groupId);
    if (assignedTo != null &&
        !(await group.collection('members').doc(assignedTo).get(_server)).exists) {
      throw ArgumentError('Choose a member of this study group.');
    }
    await group.collection('tasks').add(<String, Object?>{
      'title': cleanTitle,
      'details': cleanDetails,
      'status': StudyTaskStatus.todo.value,
      'createdBy': uid,
      'assignedTo': assignedTo,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateTask({
    required String groupId,
    required String taskId,
    required StudyTaskStatus status,
  }) async {
    _uid;
    _requireGroupId(groupId);
    await _db
        .collection('studyGroups')
        .doc(groupId)
        .collection('tasks')
        .doc(taskId)
        .update(<String, Object?>{
          'status': status.value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> updateMemberRole({
    required String groupId,
    required String memberId,
    required String role,
  }) async {
    _uid;
    _requireGroupId(groupId);
    if (!<String>{'editor', 'viewer'}.contains(role)) {
      throw ArgumentError('Choose Editor or Viewer.');
    }
    await _db
        .collection('studyGroups')
        .doc(groupId)
        .collection('members')
        .doc(memberId)
        .update(<String, Object?>{'role': role});
  }

  void _requireGroupId(String groupId) {
    if (!RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(groupId)) {
      throw ArgumentError('Invalid study group code.');
    }
  }
}
