import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../database/database_constants.dart';
import 'attachment_model.dart';

class AttachmentDao {
  const AttachmentDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<void> insert(AttachmentRecord record) => _appDatabase.run(() async {
    await (await _appDatabase.database).insert(
      DatabaseConstants.attachmentsTable,
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  });

  Future<List<AttachmentRecord>> listForOutbox({
    required String ownerUserId,
    required String outboxId,
  }) => _appDatabase.run(() async {
    final rows = await (await _appDatabase.database).query(
      DatabaseConstants.attachmentsTable,
      where: 'owner_user_id = ? AND outbox_id = ?',
      whereArgs: [ownerUserId, outboxId],
      orderBy: 'created_at ASC',
    );
    return rows.map(AttachmentRecord.fromMap).toList(growable: false);
  });
}
