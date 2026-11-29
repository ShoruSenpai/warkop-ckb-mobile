import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../attachments/attachment_dao.dart';
import '../cache/get_response_cache_repository.dart';
import '../database/database_providers.dart';
import '../history/local_history_repository.dart';
import '../outbox/outbox_repository.dart';

final outboxRepositoryProvider = Provider<OutboxRepository>(
  (ref) => OutboxRepository(ref.watch(appDatabaseProvider)),
);

final localHistoryRepositoryProvider = Provider<LocalHistoryRepository>(
  (ref) => LocalHistoryRepository(ref.watch(appDatabaseProvider)),
);

final attachmentDaoProvider = Provider<AttachmentDao>(
  (ref) => AttachmentDao(ref.watch(appDatabaseProvider)),
);

final getResponseCacheRepositoryProvider = Provider<GetResponseCacheRepository>(
  (ref) => GetResponseCacheRepository(ref.watch(appDatabaseProvider)),
);
