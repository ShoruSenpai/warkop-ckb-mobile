import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../errors/app_exception.dart';
import 'attachment_model.dart';

class AttachmentStorage {
  AttachmentStorage({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryProvider;

  Future<AttachmentRecord> store({
    required String ownerUserId,
    required String attachmentId,
    required String outboxId,
    required String sourcePath,
    required String contentType,
    DateTime? createdAt,
  }) async {
    if (ownerUserId.trim().isEmpty || outboxId.trim().isEmpty) {
      throw ArgumentError('Owner and outbox identity are required.');
    }
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(attachmentId)) {
      throw ArgumentError.value(attachmentId, 'attachmentId');
    }

    final extension = _extensionFor(contentType);
    final root = await _directoryProvider();
    final ownerDirectory = base64Url.encode(utf8.encode(ownerUserId));
    final directory = Directory(
      p.join(root.path, 'attachments', ownerDirectory),
    );
    final destination = File(p.join(directory.path, '$attachmentId$extension'));
    try {
      final source = File(sourcePath);
      if (!await source.exists()) throw const StorageException();
      await directory.create(recursive: true);
      if (await destination.exists()) throw const StorageException();
      final copied = await source.copy(destination.path);
      final length = await copied.length();
      return AttachmentRecord(
        id: attachmentId,
        ownerUserId: ownerUserId,
        outboxId: outboxId,
        filePath: copied.path,
        contentType: contentType,
        byteLength: length,
        createdAt: (createdAt ?? DateTime.now()).toUtc(),
      );
    } on FileSystemException {
      throw const StorageException();
    }
  }

  String _extensionFor(String contentType) =>
      switch (contentType.toLowerCase()) {
        'image/jpeg' => '.jpg',
        'image/png' => '.png',
        'image/webp' => '.webp',
        'image/heic' => '.heic',
        'application/pdf' => '.pdf',
        _ => '.bin',
      };
}
