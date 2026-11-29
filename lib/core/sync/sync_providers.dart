import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session_manager.dart';
import '../session/session_state.dart';
import '../storage/local/database/database_providers.dart';
import '../storage/local/providers/local_storage_providers.dart';
import 'outbox_sync_coordinator.dart';
import 'outbox_transport.dart';

final outboxTransportProvider = Provider<OutboxTransport>(
  (ref) => const UnconfiguredOutboxTransport(),
);

final outboxSyncCoordinatorProvider = Provider<OutboxSyncCoordinator>((ref) {
  return OutboxSyncCoordinator(
    outbox: ref.watch(outboxRepositoryProvider),
    history: ref.watch(localHistoryRepositoryProvider),
    database: ref.watch(appDatabaseProvider),
    transport: ref.watch(outboxTransportProvider),
    readCurrentOwner: () async {
      final session = ref.read(sessionManagerProvider).value;
      return session?.status == SessionStatus.authenticated
          ? session?.serverUserId
          : null;
    },
    onUnauthorized: (ownerUserId) => ref
        .read(sessionManagerProvider.notifier)
        .expireAfterUnauthorized(expectedServerUserId: ownerUserId),
  );
});
