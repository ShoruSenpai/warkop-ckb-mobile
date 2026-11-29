import 'package:dio/dio.dart';

import '../errors/app_exception.dart';
import '../session/session_state.dart';
import '../storage/local/database/app_database.dart';
import '../storage/local/history/local_history_repository.dart';
import '../storage/local/outbox/outbox_model.dart';
import '../storage/local/outbox/outbox_repository.dart';
import 'outbox_completion_store.dart';
import 'outbox_transport.dart';

typedef UnauthorizedHandler = Future<void> Function(String ownerUserId);
typedef CurrentOwnerReader = Future<String?> Function();

class OutboxSyncCoordinator {
  OutboxSyncCoordinator({
    required this.outbox,
    required this.history,
    required AppDatabase database,
    required this.transport,
    required this.readCurrentOwner,
    required this.onUnauthorized,
  }) : _completionStore = OutboxCompletionStore(database);

  final OutboxRepository outbox;
  final LocalHistoryRepository history;
  final OutboxCompletionStore _completionStore;
  final OutboxTransport transport;
  final CurrentOwnerReader readCurrentOwner;
  final UnauthorizedHandler onUnauthorized;
  final Map<String, Future<OutboxSyncReport>> _activePasses = {};

  Future<OutboxSyncReport> enqueueAndSync({
    required SessionState session,
    required bool hasNetworkInterface,
    required String eventType,
    required Map<String, Object?> payload,
    required DateTime occurredAt,
    String? id,
    String? idempotencyKey,
  }) async {
    final ownerUserId = _requireAuthenticatedOwner(session);
    if (await _currentOwner() != ownerUserId) {
      throw const SessionRequiredException();
    }
    final record = await outbox.enqueue(
      ownerUserId: ownerUserId,
      eventType: eventType,
      payload: payload,
      occurredAt: occurredAt,
      id: id,
      idempotencyKey: idempotencyKey,
    );
    await history.savePending(
      ownerUserId: ownerUserId,
      resourceType: eventType,
      localId: record.id,
      outboxId: record.id,
      payload: record.payload,
      updatedAt: record.createdAt,
    );
    return syncPending(
      session: session,
      hasNetworkInterface: hasNetworkInterface,
    );
  }

  Future<OutboxSyncReport> syncPending({
    required SessionState session,
    required bool hasNetworkInterface,
    CancelToken? cancelToken,
  }) {
    final ownerUserId = _requireAuthenticatedOwner(session);
    return _syncForOwner(
      ownerUserId: ownerUserId,
      hasNetworkInterface: hasNetworkInterface,
      cancelToken: cancelToken,
    );
  }

  Future<OutboxSyncReport> _syncForOwner({
    required String ownerUserId,
    required bool hasNetworkInterface,
    required CancelToken? cancelToken,
  }) async {
    if (await _currentOwner() != ownerUserId) {
      return const OutboxSyncReport();
    }
    if (!hasNetworkInterface || !transport.isConfigured) {
      return const OutboxSyncReport();
    }
    final active = _activePasses[ownerUserId];
    if (active != null) return active;

    final pass = _runPass(ownerUserId: ownerUserId, cancelToken: cancelToken);
    _activePasses[ownerUserId] = pass;
    return pass.whenComplete(() {
      if (identical(_activePasses[ownerUserId], pass)) {
        _activePasses.remove(ownerUserId);
      }
    });
  }

  Future<OutboxSyncReport> _runPass({
    required String ownerUserId,
    required CancelToken? cancelToken,
  }) async {
    var attempted = 0;
    var synced = 0;
    final pending = await outbox.pendingForOwner(ownerUserId);

    for (final record in pending) {
      if (record.ownerUserId != ownerUserId) continue;
      if (await _currentOwner() != ownerUserId) break;
      if (cancelToken?.isCancelled ?? false) break;

      final attemptedAt = DateTime.now().toUtc();
      final claimed = await outbox.markAttempt(
        ownerUserId: ownerUserId,
        id: record.id,
        status: OutboxStatus.processing,
        attemptedAt: attemptedAt,
      );
      if (!claimed) continue;
      attempted++;

      try {
        final receipt = await transport.deliver(
          record,
          cancelToken: cancelToken,
        );
        if (receipt.serverId.trim().isEmpty ||
            receipt.resourceType.trim().isEmpty) {
          throw const ParsingException();
        }
        final completed = await _completionStore.complete(
          ownerUserId: ownerUserId,
          record: record,
          receipt: receipt,
          completedAt: DateTime.now().toUtc(),
        );
        if (completed) synced++;
      } on Object catch (error) {
        final failure = _safeFailure(error);
        final isUnauthorized = error is UnauthorizedException;
        final needsReview =
            error is ForbiddenException || error is ValidationException;
        await outbox.updateStatus(
          ownerUserId: ownerUserId,
          id: record.id,
          status: needsReview ? OutboxStatus.needsReview : OutboxStatus.pending,
          updatedAt: DateTime.now().toUtc(),
          error: failure.code,
        );

        if (isUnauthorized) {
          await onUnauthorized(ownerUserId);
          return OutboxSyncReport(
            attempted: attempted,
            synced: synced,
            stoppedForUnauthorized: true,
          );
        }
        if (error is NetworkException ||
            error is TimeoutException ||
            error is ServerException ||
            error is RequestCancelledException) {
          break;
        }
      }
    }

    return OutboxSyncReport(attempted: attempted, synced: synced);
  }

  String _requireAuthenticatedOwner(SessionState session) {
    if (session.status != SessionStatus.authenticated) {
      throw const SessionRequiredException();
    }
    final owner = session.serverUserId?.trim();
    if (owner == null || owner.isEmpty) throw const SessionRequiredException();
    return owner;
  }

  Future<String?> _currentOwner() async {
    try {
      final owner = (await readCurrentOwner())?.trim();
      return owner == null || owner.isEmpty ? null : owner;
    } on Object {
      return null;
    }
  }

  _SafeFailure _safeFailure(Object error) => switch (error) {
    UnauthorizedException() => const _SafeFailure('unauthorized'),
    ForbiddenException() => const _SafeFailure('forbidden'),
    ValidationException() => const _SafeFailure('validation'),
    NetworkException() => const _SafeFailure('network'),
    TimeoutException() => const _SafeFailure('timeout'),
    ServerException() => const _SafeFailure('server'),
    ParsingException() => const _SafeFailure('parsing'),
    RequestCancelledException() => const _SafeFailure('cancelled'),
    _ => const _SafeFailure('unknown'),
  };
}

class OutboxSyncReport {
  const OutboxSyncReport({
    this.attempted = 0,
    this.synced = 0,
    this.stoppedForUnauthorized = false,
  });

  final int attempted;
  final int synced;
  final bool stoppedForUnauthorized;
}

class SessionRequiredException implements Exception {
  const SessionRequiredException();
}

class _SafeFailure {
  const _SafeFailure(this.code);

  final String code;
}
