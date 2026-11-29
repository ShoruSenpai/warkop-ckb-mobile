import '../database/app_database.dart';
import 'local_history_dao.dart';
import 'local_history_model.dart';

class LocalHistoryRepository {
  LocalHistoryRepository(AppDatabase database)
    : _dao = LocalHistoryDao(database);

  final LocalHistoryDao _dao;

  Future<void> savePending({
    required String ownerUserId,
    required String resourceType,
    required String localId,
    required Map<String, Object?> payload,
    required DateTime updatedAt,
    String? outboxId,
  }) => _dao.insertPending(
    ownerUserId: ownerUserId,
    resourceType: resourceType,
    localId: localId,
    payload: payload,
    updatedAt: updatedAt,
    outboxId: outboxId,
  );

  Future<void> saveServerPage({
    required String ownerUserId,
    required String resourceType,
    required List<ServerHistoryRecord> records,
    DateTime? refreshedAt,
  }) => _dao.upsertServerPage(
    ownerUserId: ownerUserId,
    resourceType: resourceType,
    records: records,
    refreshedAt: (refreshedAt ?? DateTime.now()).toUtc(),
  );

  Future<List<LocalHistoryRecord>> listForOwner({
    required String ownerUserId,
    required String resourceType,
  }) => _dao.list(ownerUserId: ownerUserId, resourceType: resourceType);
}
