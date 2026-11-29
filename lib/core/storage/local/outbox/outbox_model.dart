import 'dart:convert';
import 'dart:math';

enum OutboxStatus { pending, processing, synced, failed, needsReview }

extension OutboxStatusStorage on OutboxStatus {
  String get storageValue => switch (this) {
    OutboxStatus.pending => 'pending',
    OutboxStatus.processing => 'processing',
    OutboxStatus.synced => 'synced',
    OutboxStatus.failed => 'failed',
    OutboxStatus.needsReview => 'needs_review',
  };

  static OutboxStatus parse(String value) => switch (value) {
    'pending' => OutboxStatus.pending,
    'processing' => OutboxStatus.processing,
    'synced' => OutboxStatus.synced,
    'failed' => OutboxStatus.failed,
    'needs_review' => OutboxStatus.needsReview,
    _ => throw FormatException('Unknown outbox status.'),
  };
}

class OutboxRecord {
  const OutboxRecord({
    required this.id,
    required this.ownerUserId,
    required this.eventType,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.attemptCount,
    required this.occurredAt,
    required this.createdAt,
    required this.updatedAt,
    this.lastAttemptAt,
    this.lastError,
  });

  final String id;
  final String ownerUserId;
  final String eventType;
  final Map<String, Object?> payload;
  final String idempotencyKey;
  final OutboxStatus status;
  final int attemptCount;
  final DateTime occurredAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastAttemptAt;
  final String? lastError;

  Map<String, Object?> toMap() => {
    'id': id,
    'owner_user_id': ownerUserId,
    'event_type': eventType,
    'payload_json': jsonEncode(payload),
    'idempotency_key': idempotencyKey,
    'status': status.storageValue,
    'attempt_count': attemptCount,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'last_attempt_at': lastAttemptAt?.toUtc().toIso8601String(),
    'last_error': lastError,
  };

  factory OutboxRecord.fromMap(Map<String, Object?> map) => OutboxRecord(
    id: map['id']! as String,
    ownerUserId: map['owner_user_id']! as String,
    eventType: map['event_type']! as String,
    payload: Map<String, Object?>.from(
      jsonDecode(map['payload_json']! as String) as Map,
    ),
    idempotencyKey: map['idempotency_key']! as String,
    status: OutboxStatusStorage.parse(map['status']! as String),
    attemptCount: map['attempt_count']! as int,
    occurredAt: DateTime.parse(map['occurred_at']! as String),
    createdAt: DateTime.parse(map['created_at']! as String),
    updatedAt: DateTime.parse(map['updated_at']! as String),
    lastAttemptAt: map['last_attempt_at'] == null
        ? null
        : DateTime.parse(map['last_attempt_at']! as String),
    lastError: map['last_error'] as String?,
  );
}

String createLocalId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
