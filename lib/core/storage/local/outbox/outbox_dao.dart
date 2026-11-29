import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../database/database_constants.dart';
import 'outbox_model.dart';

class OutboxDao {
  const OutboxDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<void> insert(OutboxRecord record) => _appDatabase.run(() async {
    await (await _appDatabase.database).insert(
      DatabaseConstants.outboxTable,
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  });

  Future<OutboxRecord?> findById(String ownerUserId, String id) =>
      _appDatabase.run(() async {
        final rows = await (await _appDatabase.database).query(
          DatabaseConstants.outboxTable,
          where: 'owner_user_id = ? AND id = ?',
          whereArgs: [ownerUserId, id],
          limit: 1,
        );
        return rows.isEmpty ? null : OutboxRecord.fromMap(rows.single);
      });

  Future<List<OutboxRecord>> listPending(String ownerUserId) =>
      _appDatabase.run(() async {
        final rows = await (await _appDatabase.database).query(
          DatabaseConstants.outboxTable,
          where: 'owner_user_id = ? AND status IN (?, ?)',
          whereArgs: [
            ownerUserId,
            OutboxStatus.pending.storageValue,
            OutboxStatus.processing.storageValue,
          ],
          orderBy: 'created_at ASC',
        );
        return rows.map(OutboxRecord.fromMap).toList(growable: false);
      });

  Future<bool> updateAttempt({
    required String ownerUserId,
    required String id,
    required OutboxStatus status,
    required DateTime attemptedAt,
    String? error,
  }) => _appDatabase.run(() async {
    final count = await (await _appDatabase.database).rawUpdate(
      '''
      UPDATE ${DatabaseConstants.outboxTable}
      SET status = ?, attempt_count = attempt_count + 1,
          last_attempt_at = ?, updated_at = ?, last_error = ?
      WHERE owner_user_id = ? AND id = ?
      ''',
      [
        status.storageValue,
        attemptedAt.toUtc().toIso8601String(),
        attemptedAt.toUtc().toIso8601String(),
        error,
        ownerUserId,
        id,
      ],
    );
    return count == 1;
  });

  Future<bool> updateStatus({
    required String ownerUserId,
    required String id,
    required OutboxStatus status,
    required DateTime updatedAt,
    String? error,
  }) => _appDatabase.run(() async {
    final count = await (await _appDatabase.database).rawUpdate(
      '''
      UPDATE ${DatabaseConstants.outboxTable}
      SET status = ?, updated_at = ?, last_error = ?
      WHERE owner_user_id = ? AND id = ?
      ''',
      [
        status.storageValue,
        updatedAt.toUtc().toIso8601String(),
        error,
        ownerUserId,
        id,
      ],
    );
    return count == 1;
  });
}
