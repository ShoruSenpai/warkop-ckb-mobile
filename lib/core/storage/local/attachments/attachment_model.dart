class AttachmentRecord {
  const AttachmentRecord({
    required this.id,
    required this.ownerUserId,
    required this.outboxId,
    required this.filePath,
    required this.contentType,
    required this.byteLength,
    required this.createdAt,
  });

  final String id;
  final String ownerUserId;
  final String outboxId;
  final String filePath;
  final String contentType;
  final int byteLength;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'owner_user_id': ownerUserId,
    'outbox_id': outboxId,
    'file_path': filePath,
    'content_type': contentType,
    'byte_length': byteLength,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory AttachmentRecord.fromMap(Map<String, Object?> map) =>
      AttachmentRecord(
        id: map['id']! as String,
        ownerUserId: map['owner_user_id']! as String,
        outboxId: map['outbox_id']! as String,
        filePath: map['file_path']! as String,
        contentType: map['content_type']! as String,
        byteLength: map['byte_length']! as int,
        createdAt: DateTime.parse(map['created_at']! as String),
      );
}
