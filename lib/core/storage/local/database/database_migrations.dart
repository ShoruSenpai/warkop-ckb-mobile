import 'package:sqflite/sqflite.dart';

import 'database_constants.dart';

abstract final class DatabaseMigrations {
  static Future<void> create(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.outboxTable} (
        id TEXT PRIMARY KEY NOT NULL,
        owner_user_id TEXT NOT NULL,
        event_type TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        idempotency_key TEXT NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('pending', 'processing', 'synced', 'failed', 'needs_review')),
        attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
        occurred_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_attempt_at TEXT,
        last_error TEXT,
        UNIQUE (owner_user_id, idempotency_key),
        UNIQUE (owner_user_id, id)
      )
    ''');
    await db.execute('''
      CREATE INDEX outbox_owner_status_idx
      ON ${DatabaseConstants.outboxTable} (owner_user_id, status, created_at)
    ''');
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.historyTable} (
        local_id TEXT PRIMARY KEY NOT NULL,
        owner_user_id TEXT NOT NULL,
        resource_type TEXT NOT NULL,
        server_id TEXT,
        outbox_id TEXT,
        payload_json TEXT NOT NULL,
        sync_state TEXT NOT NULL CHECK (sync_state IN ('pending', 'synced')),
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX local_history_server_identity_idx
      ON ${DatabaseConstants.historyTable} (owner_user_id, resource_type, server_id)
      WHERE server_id IS NOT NULL
    ''');
    await db.execute('''
      CREATE INDEX local_history_owner_type_idx
      ON ${DatabaseConstants.historyTable} (owner_user_id, resource_type, updated_at)
    ''');
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.attachmentsTable} (
        id TEXT PRIMARY KEY NOT NULL,
        owner_user_id TEXT NOT NULL,
        outbox_id TEXT NOT NULL,
        file_path TEXT NOT NULL,
        content_type TEXT NOT NULL,
        byte_length INTEGER NOT NULL CHECK (byte_length >= 0),
        created_at TEXT NOT NULL,
        FOREIGN KEY (owner_user_id, outbox_id)
          REFERENCES ${DatabaseConstants.outboxTable} (owner_user_id, id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE INDEX attachments_owner_outbox_idx
      ON ${DatabaseConstants.attachmentsTable} (owner_user_id, outbox_id)
    ''');
  }

  static Future<void> createGetResponseCache(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.getResponseCacheTable} (
        owner_user_id TEXT NOT NULL,
        request_key TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        cached_at TEXT NOT NULL,
        PRIMARY KEY (owner_user_id, request_key)
      )
    ''');
  }

  static Future<void> upgrade(
    DatabaseExecutor db,
    int oldVersion,
    int newVersion,
  ) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      switch (version) {
        case 1:
          await create(db);
        case 2:
          await createGetResponseCache(db);
      }
    }
  }
}
