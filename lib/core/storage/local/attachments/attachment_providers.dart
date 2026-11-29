import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'attachment_storage.dart';

final attachmentStorageProvider = Provider<AttachmentStorage>(
  (ref) => AttachmentStorage(),
);
