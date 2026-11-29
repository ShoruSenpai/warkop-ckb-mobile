import 'dart:async' show Completer;
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/app_database.dart';
import 'package:warkop_ckb_mobile/core/storage/local/history/local_history_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_model.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_repository.dart';
import 'package:warkop_ckb_mobile/core/sync/outbox_sync_coordinator.dart';
import 'package:warkop_ckb_mobile/core/sync/outbox_transport.dart';

void main() {
  late Directory temp;
  late AppDatabase database;
  late OutboxRepository outbox;
  late LocalHistoryRepository history;
  late _FakeTransport transport;
  late List<String> expiredOwners;
  String? activeOwnerUserId;
  late OutboxSyncCoordinator coordinator;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('ckb_sync_');
    database = AppDatabase(
      factory: databaseFactoryFfi,
      pathProvider: () async => temp.path,
    );
    outbox = OutboxRepository(database);
    history = LocalHistoryRepository(database);
    transport = _FakeTransport();
    expiredOwners = [];
    activeOwnerUserId = 'user-a';
    coordinator = OutboxSyncCoordinator(
      outbox: outbox,
      history: history,
      database: database,
      transport: transport,
      readCurrentOwner: () async => activeOwnerUserId,
      onUnauthorized: (owner) async => expiredOwners.add(owner),
    );
  });

  tearDown(() async {
    await database.close();
    await temp.delete(recursive: true);
  });

  final userA = SessionState(
    status: SessionStatus.authenticated,
    serverUserId: 'user-a',
  );
  final userB = SessionState(
    status: SessionStatus.authenticated,
    serverUserId: 'user-b',
  );

  test(
    'persists outbox and pending history before any delivery attempt',
    () async {
      final result = await coordinator.enqueueAndSync(
        session: userA,
        hasNetworkInterface: false,
        eventType: 'attendance.check_in',
        payload: const {'local': true},
        occurredAt: DateTime.utc(2026, 11, 27),
        id: 'local-a',
        idempotencyKey: 'stable-key',
      );

      expect(result.attempted, 0);
      expect(
        (await outbox.pendingForOwner('user-a')).single.idempotencyKey,
        'stable-key',
      );
      final localHistory = await history.listForOwner(
        ownerUserId: 'user-a',
        resourceType: 'attendance.check_in',
      );
      expect(localHistory.single.syncState.name, 'pending');
      expect(transport.delivered, isEmpty);
    },
  );

  test(
    'valid receipt atomically stores owner history and marks row synced',
    () async {
      await coordinator.enqueueAndSync(
        session: userA,
        hasNetworkInterface: false,
        eventType: 'attendance.check_in',
        payload: const {'local': true},
        occurredAt: DateTime.utc(2026, 11, 27),
        id: 'local-a',
        idempotencyKey: 'stable-key',
      );
      transport.receipt = const OutboxReceipt(
        serverId: 'server-1',
        resourceType: 'attendance',
        payload: {'accepted': true},
      );

      final report = await coordinator.syncPending(
        session: userA,
        hasNetworkInterface: true,
      );

      expect(report.synced, 1);
      expect(transport.delivered.single.idempotencyKey, 'stable-key');
      expect(
        (await outbox.getById('user-a', 'local-a'))?.status,
        OutboxStatus.synced,
      );
      final rows = await history.listForOwner(
        ownerUserId: 'user-a',
        resourceType: 'attendance',
      );
      expect(rows.single.serverId, 'server-1');
      expect(rows.single.syncState.name, 'synced');
      expect(rows.single.payload, {'accepted': true});
    },
  );

  test(
    'transient error returns row to pending and preserves idempotency key',
    () async {
      await coordinator.enqueueAndSync(
        session: userA,
        hasNetworkInterface: false,
        eventType: 'pos.order',
        payload: const {'total': 1200},
        occurredAt: DateTime.utc(2026, 11, 27),
        id: 'local-a',
        idempotencyKey: 'stable-key',
      );
      transport.failure = const TimeoutException();

      await coordinator.syncPending(session: userA, hasNetworkInterface: true);

      final pending = await outbox.pendingForOwner('user-a');
      expect(pending.single.status, OutboxStatus.pending);
      expect(pending.single.idempotencyKey, 'stable-key');
      expect(pending.single.lastError, 'timeout');
      expect(
        (await history.listForOwner(
          ownerUserId: 'user-a',
          resourceType: 'pos.order',
        )).single.syncState.name,
        'pending',
      );
    },
  );

  test(
    '401 leaves row pending, stops batch, and requests session expiry',
    () async {
      for (final id in ['local-1', 'local-2']) {
        await coordinator.enqueueAndSync(
          session: userA,
          hasNetworkInterface: false,
          eventType: 'event.test',
          payload: const {},
          occurredAt: DateTime.utc(2026, 11, 27),
          id: id,
        );
      }
      transport.failure = const UnauthorizedException();

      final report = await coordinator.syncPending(
        session: userA,
        hasNetworkInterface: true,
      );

      expect(report.stoppedForUnauthorized, isTrue);
      expect(transport.delivered, hasLength(1));
      expect(expiredOwners, ['user-a']);
      expect((await outbox.pendingForOwner('user-a')), hasLength(2));
    },
  );

  test(
    '403 and validation errors require review without losing the row',
    () async {
      for (final (error, expected) in <(AppException, OutboxStatus)>[
        (const ForbiddenException(code: 'FORBIDDEN'), OutboxStatus.needsReview),
        (
          const ValidationException(
            errors: {
              'field': ['invalid'],
            },
          ),
          OutboxStatus.needsReview,
        ),
      ]) {
        await coordinator.enqueueAndSync(
          session: userA,
          hasNetworkInterface: false,
          eventType: 'event.test',
          payload: const {},
          occurredAt: DateTime.utc(2026, 11, 27),
        );
        transport.failure = error;
        await coordinator.syncPending(
          session: userA,
          hasNetworkInterface: true,
        );
        final rows = await (await database.database).query(
          'outbox',
          where: 'owner_user_id = ? AND status = ?',
          whereArgs: ['user-a', expected.storageValue],
        );
        expect(rows, isNotEmpty);
      }
    },
  );

  test(
    'session owner scopes every query and account B never delivers A rows',
    () async {
      await coordinator.enqueueAndSync(
        session: userA,
        hasNetworkInterface: false,
        eventType: 'event.test',
        payload: const {},
        occurredAt: DateTime.utc(2026, 11, 27),
        id: 'private-a',
      );

      final report = await coordinator.syncPending(
        session: userB,
        hasNetworkInterface: true,
      );

      expect(report.attempted, 0);
      expect(transport.delivered, isEmpty);
      expect(await outbox.pendingForOwner('user-a'), hasLength(1));
      expect(await outbox.pendingForOwner('user-b'), isEmpty);
    },
  );

  test(
    'overlapping calls share one pass and do not duplicate a delivery',
    () async {
      await coordinator.enqueueAndSync(
        session: userA,
        hasNetworkInterface: false,
        eventType: 'event.test',
        payload: const {},
        occurredAt: DateTime.utc(2026, 11, 27),
      );
      final gate = Completer<void>();
      transport.gate = gate;
      final first = coordinator.syncPending(
        session: userA,
        hasNetworkInterface: true,
      );
      final second = coordinator.syncPending(
        session: userA,
        hasNetworkInterface: true,
      );
      await transport.started.future;
      expect(transport.delivered, hasLength(1));
      gate.complete();
      await Future.wait<OutboxSyncReport>([first, second]);
      expect(transport.delivered, hasLength(1));
    },
  );

  test('unauthenticated caller cannot observe another account pass', () async {
    await coordinator.enqueueAndSync(
      session: userA,
      hasNetworkInterface: false,
      eventType: 'event.test',
      payload: const {},
      occurredAt: DateTime.utc(2026, 11, 27),
    );
    final gate = Completer<void>();
    transport.gate = gate;
    final activePass = coordinator.syncPending(
      session: userA,
      hasNetworkInterface: true,
    );
    await transport.started.future;

    expect(
      () => coordinator.syncPending(
        session: SessionState(status: SessionStatus.unauthenticated),
        hasNetworkInterface: true,
      ),
      throwsA(isA<SessionRequiredException>()),
    );
    gate.complete();
    await activePass;
  });

  test(
    'account switch during a pass stops before sending the next owner row',
    () async {
      for (final id in ['local-a1', 'local-a2']) {
        await coordinator.enqueueAndSync(
          session: userA,
          hasNetworkInterface: false,
          eventType: 'event.test',
          payload: const {},
          occurredAt: DateTime.utc(2026, 11, 27),
          id: id,
        );
      }
      transport.onDeliver = (_) => activeOwnerUserId = 'user-b';

      final report = await coordinator.syncPending(
        session: userA,
        hasNetworkInterface: true,
      );

      expect(report.synced, 1);
      expect(transport.delivered, hasLength(1));
      expect(await outbox.getById('user-a', 'local-a2'), isNotNull);
      expect((await outbox.pendingForOwner('user-a')).single.id, 'local-a2');
    },
  );
}

class _FakeTransport implements OutboxTransport {
  bool configured = true;
  OutboxReceipt receipt = const OutboxReceipt(
    serverId: 'server-default',
    resourceType: 'event.test',
    payload: {'accepted': true},
  );
  Object? failure;
  Completer<void>? gate;
  final started = Completer<void>();
  void Function(OutboxRecord record)? onDeliver;
  final delivered = <OutboxRecord>[];

  @override
  bool get isConfigured => configured;

  @override
  Future<OutboxReceipt> deliver(
    OutboxRecord record, {
    CancelToken? cancelToken,
  }) async {
    delivered.add(record);
    if (!started.isCompleted) started.complete();
    await gate?.future;
    onDeliver?.call(record);
    final error = failure;
    if (error != null) throw error;
    return receipt;
  }
}
