/// Lightweight view models mapped from the user's Firestore subjects and notes.
class SubjectItem {
  const SubjectItem({
    required this.id,
    required this.name,
    this.colorIndex = 0,
  });

  final String id;
  final String name;
  final int colorIndex;
}

class NoteItem {
  const NoteItem({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.body,
    required this.updatedAt,
    this.isArchived = false,
    this.deletedAt,
    this.purgeAt,
    this.tags = const <String>[],
  });

  final String id;
  final String subjectId;
  final String title;
  final String body;
  final DateTime updatedAt;
  final bool isArchived;
  final DateTime? deletedAt;
  final DateTime? purgeAt;
  final List<String> tags;

  bool get isInTrash => deletedAt != null;

  NoteItem copyWith({
    String? subjectId,
    String? title,
    String? body,
    DateTime? updatedAt,
    bool? isArchived,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    DateTime? purgeAt,
    bool clearPurgeAt = false,
    List<String>? tags,
  }) {
    return NoteItem(
      id: id,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      body: body ?? this.body,
      updatedAt: updatedAt ?? this.updatedAt,
      isArchived: isArchived ?? this.isArchived,
      deletedAt: clearDeletedAt ? null : deletedAt ?? this.deletedAt,
      purgeAt: clearPurgeAt ? null : purgeAt ?? this.purgeAt,
      tags: tags ?? this.tags,
    );
  }

  String formattedLastEdited([DateTime? now]) {
    final Duration diff = (now ?? DateTime.now()).difference(updatedAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
