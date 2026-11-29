import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../database/database_constants.dart';

class GetResponseCacheDao {
  const GetResponseCacheDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<void> upsert({
    required String ownerUserId,
    required String requestKey,
    required Object? payload,
    required DateTime cachedAt,
  }) => _appDatabase.run(() async {
    final db = await _appDatabase.database;
    await db.insert(DatabaseConstants.getResponseCacheTable, {
      'owner_user_id': ownerUserId,
      'request_key': requestKey,
      'payload_json': jsonEncode(payload),
      'cached_at': cachedAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<GetResponseCacheEntry?> get({
    required String ownerUserId,
    required String requestKey,
  }) => _appDatabase.run(() async {
    final rows = await (await _appDatabase.database).query(
      DatabaseConstants.getResponseCacheTable,
      where: 'owner_user_id = ? AND request_key = ?',
      whereArgs: [ownerUserId, requestKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return GetResponseCacheEntry(
      payload: jsonDecode(row['payload_json']! as String),
      cachedAt: DateTime.parse(row['cached_at']! as String),
    );
  });
}

class GetResponseCacheEntry {
  const GetResponseCacheEntry({required this.payload, required this.cachedAt});

  final Object? payload;
  final DateTime cachedAt;
}
