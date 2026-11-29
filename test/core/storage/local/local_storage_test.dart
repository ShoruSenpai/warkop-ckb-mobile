import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart' as app_errors;
import 'package:warkop_ckb_mobile/core/storage/local/attachments/attachment_storage.dart';
import 'package:warkop_ckb_mobile/core/storage/local/attachments/attachment_dao.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/app_database.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/database_constants.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/database_migrations.dart';
import 'package:warkop_ckb_mobile/core/storage/local/history/local_history_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/local/history/local_history_model.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_model.dart';

void main() {
  late Directory temporaryDirectory;
  late AppDatabase appDatabase;
  late OutboxRepository outbox;
  late LocalHistoryRepository history;
  late AttachmentDao attachments;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('ckb_local_');
    appDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      pathProvider: () async => temporaryDirectory.path,
    );
    outbox = OutboxRepository(appDatabase);
    history = LocalHistoryRepository(appDatabase);
    attachments = AttachmentDao(appDatabase);
  });

  tearDown(() async {
    await appDatabase.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'creates versioned schema and preserves outbox data after reopen',
    () async {
      final record = await outbox.enqueue(
        ownerUserId: 'user-a',
        eventType: 'attendance.check_in',
        payload: {'latitude': -6.2},
        occurredAt: DateTime.utc(2026, 11, 26, 3),
        id: 'local-1',
        idempotencyKey: 'idem-1',
      );

      expect(record.status.name, 'pending');
      expect(await appDatabase.version, 2);

      await appDatabase.close();
      await appDatabase.open();

      final restored = await outbox.getById('user-a', 'local-1');
      expect(restored?.payload, {'latitude': -6.2});
      expect(restored?.idempotencyKey, 'idem-1');
    },
  );

  test(
    'keeps outbox data isolated by account and preserves retry identity',
    () async {
      final original = await outbox.enqueue(
        ownerUserId: 'user-a',
        eventType: 'pos.order',
        payload: {'total': 12000},
        occurredAt: DateTime.utc(2026, 11, 26),
        id: 'local-a',
        idempotencyKey: 'stable-key',
      );
      await outbox.markAttempt(
        ownerUserId: 'user-a',
        id: original.id,
        status: OutboxStatus.pending,
        error: 'timeout',
      );

      expect(await outbox.getById('user-b', original.id), isNull);
      final pending = await outbox.pendingForOwner('user-a');
      expect(pending.single.idempotencyKey, 'stable-key');
      expect(pending.single.attemptCount, 1);
      expect(pending.single.lastError, 'timeout');
      expect(await outbox.pendingForOwner('user-b'), isEmpty);
      await expectLater(
        outbox.enqueue(
          ownerUserId: 'user-a',
          eventType: 'pos.order',
          payload: const {'total': 1},
          occurredAt: DateTime.utc(2026, 11, 26),
          id: 'local-duplicate',
          idempotencyKey: 'stable-key',
        ),
        throwsA(isA<app_errors.DatabaseException>()),
      );
      expect(await outbox.pendingForOwner('user-a'), hasLength(1));
    },
  );

  test('upgrades a version zero database without deleting its file', () async {
    final path = p.join(temporaryDirectory.path, DatabaseConstants.fileName);
    final oldDatabase = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {},
      ),
    );
    await oldDatabase.setVersion(0);
    await oldDatabase.close();

    await appDatabase.open();

    expect(await appDatabase.version, 2);
    final rows = await (await appDatabase.database).rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'outbox'",
    );
    expect(rows, hasLength(1));
  });

  test(
    'adds GET cache table when upgrading version one without losing rows',
    () async {
      final path = p.join(temporaryDirectory.path, DatabaseConstants.fileName);
      final oldDatabase = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) => DatabaseMigrations.create(db),
        ),
      );
      await oldDatabase.insert('local_history', {
        'local_id': 'history-existing',
        'owner_user_id': 'user-a',
        'resource_type': 'attendance',
        'server_id': 'server-7',
        'outbox_id': null,
        'payload_json': '{"id":7}',
        'sync_state': 'synced',
        'updated_at': '2026-11-29T00:00:00.000Z',
      });
      await oldDatabase.close();

      await appDatabase.open();

      final db = await appDatabase.database;
      expect(await db.getVersion(), 2);
      expect(
        await db.query(
          'local_history',
          where: 'local_id = ?',
          whereArgs: ['history-existing'],
        ),
        hasLength(1),
      );
      expect(
        await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'get_response_cache'",
        ),
        hasLength(1),
      );
    },
  );

  test(
    'history refresh updates server rows without overwriting pending rows',
    () async {
      await history.savePending(
        ownerUserId: 'user-a',
        resourceType: 'attendance',
        localId: 'local-pending',
        payload: {'state': 'waiting'},
        updatedAt: DateTime.utc(2026, 11, 25),
      );
      await history.saveServerPage(
        ownerUserId: 'user-a',
        resourceType: 'attendance',
        records: [
          const ServerHistoryRecord(
            serverId: 'server-1',
            payload: {'state': 'ok'},
          ),
        ],
        refreshedAt: DateTime.utc(2026, 11, 26),
      );
      await history.saveServerPage(
        ownerUserId: 'user-a',
        resourceType: 'attendance',
        records: [
          const ServerHistoryRecord(
            serverId: 'server-1',
            payload: {'state': 'updated'},
          ),
        ],
        refreshedAt: DateTime.utc(2026, 11, 27),
      );

      final rows = await history.listForOwner(
        ownerUserId: 'user-a',
        resourceType: 'attendance',
      );
      expect(rows, hasLength(2));
      expect(
        rows.singleWhere((row) => row.localId == 'local-pending').payload,
        {'state': 'waiting'},
      );
      expect(rows.singleWhere((row) => row.serverId == 'server-1').payload, {
        'state': 'updated',
      });
      expect(
        await history.listForOwner(
          ownerUserId: 'user-b',
          resourceType: 'attendance',
        ),
        isEmpty,
      );
    },
  );

  test(
    'copies attachments into private storage and stores metadata only',
    () async {
      final source = File(p.join(temporaryDirectory.path, 'selfie.jpg'));
      await source.writeAsBytes([1, 2, 3]);
      final privateDirectory = Directory(
        p.join(temporaryDirectory.path, 'private'),
      );
      final storage = AttachmentStorage(
        directoryProvider: () async => privateDirectory,
      );

      final attachment = await storage.store(
        ownerUserId: 'user-a',
        attachmentId: 'attachment-1',
        outboxId: 'outbox-1',
        sourcePath: source.path,
        contentType: 'image/jpeg',
      );

      expect(attachment.filePath, startsWith(privateDirectory.path));
      expect(await File(attachment.filePath).readAsBytes(), [1, 2, 3]);
      expect(await source.exists(), isTrue);
      expect(attachment.byteLength, 3);
      await expectLater(
        storage.store(
          ownerUserId: 'user-a',
          attachmentId: 'attachment-1',
          outboxId: 'outbox-1',
          sourcePath: source.path,
          contentType: 'image/jpeg',
        ),
        throwsA(isA<app_errors.StorageException>()),
      );
      expect(await File(attachment.filePath).readAsBytes(), [1, 2, 3]);

      await outbox.enqueue(
        ownerUserId: 'user-a',
        eventType: 'attendance.check_in',
        payload: const {},
        occurredAt: DateTime.utc(2026, 11, 26),
        id: 'outbox-1',
        idempotencyKey: 'outbox-idem-1',
      );
      await attachments.insert(attachment);
      expect(
        (await attachments.listForOutbox(
          ownerUserId: 'user-a',
          outboxId: 'outbox-1',
        )).single.filePath,
        attachment.filePath,
      );
      expect(
        await attachments.listForOutbox(
          ownerUserId: 'user-b',
          outboxId: 'outbox-1',
        ),
        isEmpty,
      );
    },
  );
}
