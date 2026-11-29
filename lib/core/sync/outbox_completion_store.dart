import 'dart:convert';

import '../storage/local/database/app_database.dart';
import '../storage/local/database/database_constants.dart';
import '../storage/local/outbox/outbox_model.dart';
import 'outbox_transport.dart';

class OutboxCompletionStore {
  const OutboxCompletionStore(this._database);

  final AppDatabase _database;

  Future<bool> complete({
    required String ownerUserId,
    required OutboxRecord record,
    required OutboxReceipt receipt,
    required DateTime completedAt,
  }) => _database.run(() async {
    final db = await _database.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        DatabaseConstants.outboxTable,
        columns: ['id'],
        where: 'owner_user_id = ? AND id = ? AND status = ?',
        whereArgs: [
          ownerUserId,
          record.id,
          OutboxStatus.processing.storageValue,
        ],
        limit: 1,
      );
      if (rows.isEmpty) return false;

      final linkedHistory = await txn.query(
        DatabaseConstants.historyTable,
        columns: ['local_id'],
        where: 'owner_user_id = ? AND outbox_id = ?',
        whereArgs: [ownerUserId, record.id],
        limit: 1,
      );
      final updatedAt = completedAt.toUtc().toIso8601String();
      if (linkedHistory.isEmpty) {
        await txn.insert(DatabaseConstants.historyTable, {
          'local_id': record.id,
          'owner_user_id': ownerUserId,
          'resource_type': receipt.resourceType,
          'server_id': receipt.serverId,
          'outbox_id': record.id,
          'payload_json': jsonEncode(receipt.payload),
          'sync_state': 'synced',
          'updated_at': updatedAt,
        });
      } else {
        await txn.update(
          DatabaseConstants.historyTable,
          {
            'resource_type': receipt.resourceType,
            'server_id': receipt.serverId,
            'payload_json': jsonEncode(receipt.payload),
            'sync_state': 'synced',
            'updated_at': updatedAt,
          },
          where: 'owner_user_id = ? AND outbox_id = ?',
          whereArgs: [ownerUserId, record.id],
        );
      }

      final count = await txn.update(
        DatabaseConstants.outboxTable,
        {
          'status': OutboxStatus.synced.storageValue,
          'updated_at': updatedAt,
          'last_error': null,
        },
        where: 'owner_user_id = ? AND id = ? AND status = ?',
        whereArgs: [
          ownerUserId,
          record.id,
          OutboxStatus.processing.storageValue,
        ],
      );
      if (count != 1) throw const OutboxCompletionConflictException();
      return true;
    });
  });
}

class OutboxCompletionConflictException implements Exception {
  const OutboxCompletionConflictException();
}
