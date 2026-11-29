import 'outbox_dao.dart';
import 'outbox_model.dart';
import '../database/app_database.dart';

class OutboxRepository {
  OutboxRepository(AppDatabase database) : _dao = OutboxDao(database);

  final OutboxDao _dao;

  Future<OutboxRecord> enqueue({
    required String ownerUserId,
    required String eventType,
    required Map<String, Object?> payload,
    required DateTime occurredAt,
    String? id,
    String? idempotencyKey,
    DateTime? createdAt,
  }) async {
    _requireIdentity(ownerUserId, 'ownerUserId');
    _requireIdentity(eventType, 'eventType');
    final now = (createdAt ?? DateTime.now()).toUtc();
    final record = OutboxRecord(
      id: id ?? createLocalId(),
      ownerUserId: ownerUserId,
      eventType: eventType,
      payload: Map.unmodifiable(payload),
      idempotencyKey: idempotencyKey ?? createLocalId(),
      status: OutboxStatus.pending,
      attemptCount: 0,
      occurredAt: occurredAt.toUtc(),
      createdAt: now,
      updatedAt: now,
    );
    await _dao.insert(record);
    return record;
  }

  Future<OutboxRecord?> getById(String ownerUserId, String id) =>
      _dao.findById(ownerUserId, id);

  Future<List<OutboxRecord>> pendingForOwner(String ownerUserId) =>
      _dao.listPending(ownerUserId);

  Future<bool> markAttempt({
    required String ownerUserId,
    required String id,
    required OutboxStatus status,
    String? error,
    DateTime? attemptedAt,
  }) => _dao.updateAttempt(
    ownerUserId: ownerUserId,
    id: id,
    status: status,
    attemptedAt: (attemptedAt ?? DateTime.now()).toUtc(),
    error: error,
  );

  Future<bool> updateStatus({
    required String ownerUserId,
    required String id,
    required OutboxStatus status,
    required DateTime updatedAt,
    String? error,
  }) => _dao.updateStatus(
    ownerUserId: ownerUserId,
    id: id,
    status: status,
    updatedAt: updatedAt,
    error: error,
  );

  void _requireIdentity(String value, String field) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, field, 'must not be empty');
    }
  }
}
