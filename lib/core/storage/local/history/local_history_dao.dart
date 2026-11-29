import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../database/database_constants.dart';
import '../outbox/outbox_model.dart';
import 'local_history_model.dart';

class LocalHistoryDao {
  const LocalHistoryDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<void> insertPending({
    required String ownerUserId,
    required String resourceType,
    required String localId,
    required Map<String, Object?> payload,
    required DateTime updatedAt,
    String? outboxId,
  }) => _appDatabase.run(() async {
    final db = await _appDatabase.database;
    final values = {
      'local_id': localId,
      'owner_user_id': ownerUserId,
      'resource_type': resourceType,
      'server_id': null,
      'outbox_id': outboxId,
      'payload_json': jsonEncode(payload),
      'sync_state': 'pending',
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
    await db.transaction((txn) async {
      final existing = await txn.query(
        DatabaseConstants.historyTable,
        columns: ['sync_state'],
        where: 'owner_user_id = ? AND local_id = ?',
        whereArgs: [ownerUserId, localId],
        limit: 1,
      );
      if (existing.isEmpty) {
        await txn.insert(DatabaseConstants.historyTable, values);
      } else if (existing.single['sync_state'] == 'pending') {
        await txn.update(
          DatabaseConstants.historyTable,
          values,
          where: 'owner_user_id = ? AND local_id = ? AND sync_state = ?',
          whereArgs: [ownerUserId, localId, 'pending'],
        );
      }
    });
  });

  Future<void> upsertServerPage({
    required String ownerUserId,
    required String resourceType,
    required List<ServerHistoryRecord> records,
    required DateTime refreshedAt,
  }) => _appDatabase.run(() async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      for (final record in records) {
        final existing = await txn.query(
          DatabaseConstants.historyTable,
          columns: ['local_id'],
          where: 'owner_user_id = ? AND resource_type = ? AND server_id = ?',
          whereArgs: [ownerUserId, resourceType, record.serverId],
          limit: 1,
        );
        final values = {
          'owner_user_id': ownerUserId,
          'resource_type': resourceType,
          'server_id': record.serverId,
          'payload_json': jsonEncode(record.payload),
          'sync_state': 'synced',
          'updated_at': refreshedAt.toUtc().toIso8601String(),
        };
        if (existing.isEmpty) {
          await txn.insert(DatabaseConstants.historyTable, {
            'local_id': createLocalId(),
            ...values,
          }, conflictAlgorithm: ConflictAlgorithm.abort);
        } else {
          await txn.update(
            DatabaseConstants.historyTable,
            values,
            where: 'owner_user_id = ? AND local_id = ? AND sync_state = ?',
            whereArgs: [ownerUserId, existing.single['local_id'], 'synced'],
          );
        }
      }
    });
  });

  Future<List<LocalHistoryRecord>> list({
    required String ownerUserId,
    required String resourceType,
  }) => _appDatabase.run(() async {
    final rows = await (await _appDatabase.database).query(
      DatabaseConstants.historyTable,
      where: 'owner_user_id = ? AND resource_type = ?',
      whereArgs: [ownerUserId, resourceType],
      orderBy: 'updated_at DESC, local_id ASC',
    );
    return rows.map(LocalHistoryRecord.fromMap).toList(growable: false);
  });
}
