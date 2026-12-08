class Deck {
  final String id;
  final String ownerId;
  final String? subjectId;
  final String title;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleting;
  final bool isArchived;
  final DateTime? deletedAt;
  final DateTime? purgeAt;

  const Deck({
    required this.id,
    required this.ownerId,
    this.subjectId,
    required this.title,
    this.description = '',
    required this.createdAt,
    required this.updatedAt,
    this.isDeleting = false,
    this.isArchived = false,
    this.deletedAt,
    this.purgeAt,
  });

  bool get isInTrash => deletedAt != null;

  Deck copyWith({
    DateTime? updatedAt,
    bool? isArchived,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    DateTime? purgeAt,
    bool clearPurgeAt = false,
  }) {
    return Deck(
      id: id,
      ownerId: ownerId,
      subjectId: subjectId,
      title: title,
      description: description,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleting: isDeleting,
      isArchived: isArchived ?? this.isArchived,
      deletedAt: clearDeletedAt ? null : deletedAt ?? this.deletedAt,
      purgeAt: clearPurgeAt ? null : purgeAt ?? this.purgeAt,
    );
  }
}
