import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:warkop_ckb_mobile/core/storage/local/attachments/attachment_storage.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/app_database.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_model.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SQLite persists owner-scoped outbox data on Android', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);
    final fileName = 'integration-${DateTime.now().microsecondsSinceEpoch}.db';
    final database = AppDatabase(fileName: fileName);
    final outbox = OutboxRepository(database);

    try {
      final created = await outbox.enqueue(
        ownerUserId: 'android-test-owner',
        eventType: 'test.persistence',
        payload: {'origin': 'tecno'},
        occurredAt: DateTime.now(),
      );
      expect(created.status, OutboxStatus.pending);
      expect(await outbox.pendingForOwner('other-owner'), isEmpty);

      final databasePath = p.join(await getDatabasesPath(), fileName);
      await database.close();
      await database.open();
      expect(
        (await outbox.getById('android-test-owner', created.id))?.payload,
        {'origin': 'tecno'},
      );
      await database.close();
      await deleteDatabase(databasePath);
    } finally {
      await database.close();
      await deleteDatabase(p.join(await getDatabasesPath(), fileName));
    }
  });

  testWidgets('attachments are copied into Android app-private storage', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);
    final temporaryDirectory = await getTemporaryDirectory().timeout(
      const Duration(seconds: 15),
    );
    final source = File(
      p.join(
        temporaryDirectory.path,
        'source-${DateTime.now().microsecondsSinceEpoch}.jpg',
      ),
    );
    await source.writeAsBytes([1, 2, 3, 4]);
    String? copiedPath;

    try {
      final attachment = await AttachmentStorage().store(
        ownerUserId: 'android-test-owner',
        attachmentId:
            'attachment-test-${DateTime.now().microsecondsSinceEpoch}',
        outboxId: 'outbox-test',
        sourcePath: source.path,
        contentType: 'image/jpeg',
      );
      copiedPath = attachment.filePath;

      final applicationSupport = await getApplicationSupportDirectory().timeout(
        const Duration(seconds: 15),
      );
      expect(attachment.filePath, startsWith(applicationSupport.path));
      expect(await File(attachment.filePath).readAsBytes(), [1, 2, 3, 4]);
      expect(await source.exists(), isTrue);
    } finally {
      if (copiedPath != null) await File(copiedPath).delete();
      if (await source.exists()) await source.delete();
    }
  });
}
