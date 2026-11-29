import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/local_session_policy.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/session/session_repository.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/local/attachments/attachment_dao.dart';
import 'package:warkop_ckb_mobile/core/storage/local/attachments/attachment_storage.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/app_database.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  group('SessionManager startup', () {
    test('does not validate when no token is stored', () async {
      final storage = MemorySecureStorage();
      final repository = ControlledSessionRepository();
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);

      final state = await waitForStatus(
        container,
        SessionStatus.unauthenticated,
      );

      expect(state.status, SessionStatus.unauthenticated);
      expect(repository.calls, 0);
    });

    test('treats a blank token as absent', () async {
      final storage = MemorySecureStorage()
        ..values[SecureStorageKeys.accessToken] = '  ';
      final repository = ControlledSessionRepository();
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);

      final state = await waitForStatus(
        container,
        SessionStatus.unauthenticated,
      );

      expect(state.status, SessionStatus.unauthenticated);
      expect(repository.calls, 0);
    });

    test(
      'expires a validated Employee session without login timestamp metadata',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(
          storage,
          repository,
          seedEmployeeActivity: false,
        );
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.expired);

        expect(state.status, SessionStatus.expired);
        expect(storage.values, isEmpty);
      },
    );

    test(
      'expires an Employee session locally before offline validation',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29, 12));
        final storage = MemorySecureStorage()
          ..values.addAll({
            SecureStorageKeys.accessToken: 'opaque-token',
            SecureStorageKeys.localRole: 'employee',
            SecureStorageKeys.localUserId: 'server-user-a',
            SecureStorageKeys.employeeSessionStartedAt: clock.now
                .subtract(employeeLocalSessionWindow)
                .toIso8601String(),
          });
        final repository = ControlledSessionRepository()
          ..failure = const SessionValidationUnavailableException();
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.expired);

        expect(state.status, SessionStatus.expired);
        expect(repository.calls, 0);
        expect(storage.values, isEmpty);
      },
    );

    test(
      'restores Employee locally when server validation is unavailable',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29, 12));
        final startedAt = clock.now.subtract(const Duration(hours: 2));
        final storage = MemorySecureStorage()
          ..values.addAll({
            SecureStorageKeys.accessToken: 'opaque-token',
            SecureStorageKeys.localRole: 'employee',
            SecureStorageKeys.localUserId: 'server-user-a',
            SecureStorageKeys.employeeSessionStartedAt: startedAt
                .toIso8601String(),
          });
        final repository = ControlledSessionRepository()
          ..failure = const SessionValidationUnavailableException();
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);

        final state = await waitForStatus(
          container,
          SessionStatus.authenticated,
        );

        expect(state.serverRole, 'employee');
        expect(state.localExpiresAt, startedAt.add(employeeLocalSessionWindow));
        expect(state.serverValidated, isFalse);
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      },
    );

    test(
      'online validation does not refresh Employee local activity',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29));
        final sessionStarted = clock.now.subtract(const Duration(hours: 23));
        final storage = MemorySecureStorage()
          ..values.addAll({
            SecureStorageKeys.accessToken: 'opaque-token',
            SecureStorageKeys.employeeSessionStartedAt: sessionStarted
                .toIso8601String(),
          });
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);

        await waitForStatus(container, SessionStatus.authenticated);

        expect(
          storage.values[SecureStorageKeys.employeeSessionStartedAt],
          sessionStarted.toIso8601String(),
        );
      },
    );

    test(
      'cannot establish Employee session if activity metadata cannot persist',
      () async {
        final storage = MemorySecureStorage();
        final repository = ControlledSessionRepository();
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.unauthenticated);
        storage.values[SecureStorageKeys.accessToken] = 'opaque-token';
        storage.writeFailure = Exception('private storage detail');

        await expectLater(
          container
              .read(sessionManagerProvider.notifier)
              .establishAfterLogin(
                serverUserId: 'server-user-a',
                serverRole: 'employee',
              ),
          throwsA(isA<StorageException>()),
        );

        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.error,
        );
        expect(
          storage.values.containsKey(SecureStorageKeys.accessToken),
          isFalse,
        );
      },
    );

    test(
      'Employee interaction does not extend the absolute session deadline',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29));
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);
        final initial =
            storage.values[SecureStorageKeys.employeeSessionStartedAt];

        clock.advance(const Duration(hours: 2));
        await container
            .read(sessionManagerProvider.notifier)
            .recordUserActivity();

        expect(
          storage.values[SecureStorageKeys.employeeSessionStartedAt],
          initial,
        );
        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.authenticated,
        );
        clock.advance(const Duration(hours: 22));
        await container
            .read(sessionManagerProvider.notifier)
            .expireIfInactive();
        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.expired,
        );
      },
    );

    test(
      'activity and resume checks leave the absolute expiry unchanged',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29));
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);
        final initial =
            storage.values[SecureStorageKeys.employeeSessionStartedAt];

        clock.advance(const Duration(hours: 1));
        await container
            .read(sessionManagerProvider.notifier)
            .recordUserActivity();
        await container
            .read(sessionManagerProvider.notifier)
            .expireIfInactive();

        expect(
          storage.values[SecureStorageKeys.employeeSessionStartedAt],
          initial,
        );
        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.authenticated,
        );
      },
    );

    test(
      'Employee inactivity expires and clears only session metadata',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29));
        final storage = MemorySecureStorage()
          ..values.addAll({
            SecureStorageKeys.accessToken: 'opaque-token',
            SecureStorageKeys.employeeSessionStartedAt: clock.now
                .toIso8601String(),
            'unrelated.setting': 'keep-me',
          });
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);

        clock.advance(employeeLocalSessionWindow);
        await container
            .read(sessionManagerProvider.notifier)
            .recordUserActivity();

        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.expired,
        );
        expect(storage.values, {'unrelated.setting': 'keep-me'});
      },
    );

    test(
      'Cashier local session does not expire or write Employee activity',
      () async {
        final clock = FakeSessionClock(DateTime.utc(2026, 11, 29));
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'cashier',
            ),
          );
        final container = createContainer(
          storage,
          repository,
          now: () => clock.now,
        );
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);

        clock.advance(const Duration(days: 365));
        await container
            .read(sessionManagerProvider.notifier)
            .recordUserActivity();
        await container
            .read(sessionManagerProvider.notifier)
            .expireIfInactive();

        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.authenticated,
        );
        expect(
          storage.values.containsKey(
            SecureStorageKeys.employeeSessionStartedAt,
          ),
          isFalse,
        );
      },
    );

    test(
      'stays pending until the repository confirms the server identity',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository();
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);
        final stateFuture = waitForStatus(
          container,
          SessionStatus.authenticated,
        );
        await repository.started.future;

        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.pendingValidation,
        );
        repository.result.complete(
          const SessionValidationResult.validated(
            serverUserId: 'server-user-a',
            serverRole: 'employee',
          ),
        );

        final state = await stateFuture;
        expect(state.status, SessionStatus.authenticated);
        expect(state.serverUserId, 'server-user-a');
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      },
    );

    test('deletes only the token when the repository reports expiry', () async {
      final storage = MemorySecureStorage()
        ..values.addAll({
          SecureStorageKeys.accessToken: 'expired-token',
          'unrelated.setting': 'keep-me',
        });
      final repository = ControlledSessionRepository()
        ..result.complete(const SessionValidationResult.expired());
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);

      final state = await waitForStatus(container, SessionStatus.expired);

      expect(state.status, SessionStatus.expired);
      expect(storage.values, {'unrelated.setting': 'keep-me'});
    });

    test('keeps the token and reports error when production validation is unavailable', () async {
      final storage = MemorySecureStorage()
        ..values[SecureStorageKeys.accessToken] = 'opaque-token';
      final container = ProviderContainer(
        overrides: [flutterSecureStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);

      final state = await waitForStatus(container, SessionStatus.error);

      expect(state.status, SessionStatus.error);
      expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
    });

    test(
      'maps validation exceptions to error without exposing their message',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..failure = Exception('server body secret-value');
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.error);

        expect(state.status, SessionStatus.error);
        expect(state.toString(), isNot(contains('secret-value')));
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      },
    );

    test('maps repository Error failures to error without retrying', () async {
      final storage = MemorySecureStorage()
        ..values[SecureStorageKeys.accessToken] = 'opaque-token';
      final repository = ControlledSessionRepository()
        ..failure = StateError('raw repository error');
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);

      final state = await waitForStatus(container, SessionStatus.error);

      expect(state.status, SessionStatus.error);
      expect(repository.calls, 1);
      expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      expect(
        container.read(sessionManagerProvider),
        isA<AsyncData<SessionState>>(),
      );
    });

    test(
      'maps non-Exception repository failures to error without retrying',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..failure = 'raw non-exception failure';
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.error);

        expect(state.status, SessionStatus.error);
        expect(repository.calls, 1);
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
        expect(
          container.read(sessionManagerProvider),
          isA<AsyncData<SessionState>>(),
        );
      },
    );

    test(
      'does not authenticate a validation result without a server user ID',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: ' ',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.error);

        expect(state.status, SessionStatus.error);
        expect(state.serverUserId, isNull);
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      },
    );

    test(
      'does not authenticate a validation result without a server role',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: ' ',
            ),
          );
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.error);

        expect(state.serverUserId, isNull);
        expect(state.serverRole, isNull);
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      },
    );

    test(
      'storage read failure reports error without calling the repository',
      () async {
        final storage = MemorySecureStorage()
          ..readFailure = Exception('credential secret-value');
        final repository = ControlledSessionRepository();
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);

        final state = await waitForStatus(container, SessionStatus.error);

        expect(state.status, SessionStatus.error);
        expect(state.toString(), isNot(contains('secret-value')));
        expect(repository.calls, 0);
      },
    );

    test('logout deletes only the token key', () async {
      final storage = MemorySecureStorage()
        ..values.addAll({
          SecureStorageKeys.accessToken: 'opaque-token',
          'unrelated.setting': 'keep-me',
        });
      final repository = ControlledSessionRepository()
        ..result.complete(
          const SessionValidationResult.validated(
            serverUserId: 'server-user-a',
            serverRole: 'employee',
          ),
        );
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);
      await waitForStatus(container, SessionStatus.authenticated);

      await container.read(sessionManagerProvider.notifier).logout();

      expect(
        container.read(sessionManagerProvider).value?.status,
        SessionStatus.unauthenticated,
      );
      expect(storage.values, {'unrelated.setting': 'keep-me'});
    });

    test('stale 401 for account A does not expire account B', () async {
      final storage = MemorySecureStorage()
        ..values.addAll({
          SecureStorageKeys.accessToken: 'account-b-token',
          'unrelated.setting': 'keep-me',
        });
      final repository = ControlledSessionRepository()
        ..result.complete(
          const SessionValidationResult.validated(
            serverUserId: 'server-user-b',
            serverRole: 'cashier',
          ),
        );
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);
      await waitForStatus(container, SessionStatus.authenticated);

      await container
          .read(sessionManagerProvider.notifier)
          .expireAfterUnauthorized(expectedServerUserId: 'server-user-a');

      expect(
        container.read(sessionManagerProvider).value?.serverUserId,
        'server-user-b',
      );
      expect(storage.values, {
        SecureStorageKeys.accessToken: 'account-b-token',
        SecureStorageKeys.localRole: 'cashier',
        SecureStorageKeys.localUserId: 'server-user-b',
        'unrelated.setting': 'keep-me',
      });
    });

    test(
      'logout maps storage Error failures to error without exposing details',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);
        storage.deleteFailure = StateError('raw storage error');

        await container.read(sessionManagerProvider.notifier).logout();

        final state = await waitForStatus(container, SessionStatus.error);
        expect(state.toString(), isNot(contains('raw storage error')));
        expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
      },
    );

    test(
      'late validation success cannot restore the session after logout',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository();
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);
        final pendingState = waitForStatus(
          container,
          SessionStatus.pendingValidation,
        );
        await repository.started.future;
        await pendingState;

        await container.read(sessionManagerProvider.notifier).logout();
        repository.result.complete(
          const SessionValidationResult.validated(
            serverUserId: 'old-server-user',
            serverRole: 'employee',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.unauthenticated,
        );
        expect(
          container.read(sessionManagerProvider).value?.serverUserId,
          isNull,
        );
        expect(storage.values, isEmpty);
      },
    );
  });

  group('SessionManager and persisted offline data', () {
    late Directory temporaryDirectory;
    late AppDatabase database;
    late OutboxRepository outbox;
    late AttachmentDao attachmentDao;
    late AttachmentStorage attachmentStorage;
    late String attachmentPath;

    setUp(() async {
      temporaryDirectory = await Directory.systemTemp.createTemp(
        'ckb_session_',
      );
      database = AppDatabase(
        factory: databaseFactoryFfi,
        pathProvider: () async => temporaryDirectory.path,
      );
      outbox = OutboxRepository(database);
      attachmentDao = AttachmentDao(database);
      attachmentStorage = AttachmentStorage(
        directoryProvider: () async => Directory(
          '${temporaryDirectory.path}${Platform.pathSeparator}private',
        ),
      );
      await outbox.enqueue(
        ownerUserId: 'server-user-a',
        eventType: 'attendance.check_in',
        payload: const {'state': 'pending'},
        occurredAt: DateTime.utc(2026, 11, 27),
        id: 'outbox-a',
        idempotencyKey: 'idem-a',
      );
      final source = File(
        '${temporaryDirectory.path}${Platform.pathSeparator}selfie.jpg',
      );
      await source.writeAsBytes([1, 2, 3]);
      final attachment = await attachmentStorage.store(
        ownerUserId: 'server-user-a',
        attachmentId: 'attachment-a',
        outboxId: 'outbox-a',
        sourcePath: source.path,
        contentType: 'image/jpeg',
      );
      attachmentPath = attachment.filePath;
      await attachmentDao.insert(attachment);
    });

    tearDown(() async {
      await database.close();
      await temporaryDirectory.delete(recursive: true);
    });

    test(
      'logout preserves outbox and attachment data for its original owner',
      () async {
        final storage = MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-token';
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);

        await container.read(sessionManagerProvider.notifier).logout();

        expect(await outbox.getById('server-user-a', 'outbox-a'), isNotNull);
        expect(await outbox.getById('server-user-b', 'outbox-a'), isNull);
        expect(
          await attachmentDao.listForOutbox(
            ownerUserId: 'server-user-a',
            outboxId: 'outbox-a',
          ),
          hasLength(1),
        );
        expect(
          await attachmentDao.listForOutbox(
            ownerUserId: 'server-user-b',
            outboxId: 'outbox-a',
          ),
          isEmpty,
        );
        expect(await File(attachmentPath).readAsBytes(), [1, 2, 3]);
      },
    );

    test('token expiry preserves outbox and attachment files', () async {
      final storage = MemorySecureStorage()
        ..values[SecureStorageKeys.accessToken] = 'expired-token';
      final repository = ControlledSessionRepository()
        ..result.complete(const SessionValidationResult.expired());
      final container = createContainer(storage, repository);
      addTearDown(container.dispose);

      final state = await waitForStatus(container, SessionStatus.expired);

      expect(state.status, SessionStatus.expired);
      expect(await outbox.getById('server-user-a', 'outbox-a'), isNotNull);
      expect(
        await attachmentDao.listForOutbox(
          ownerUserId: 'server-user-a',
          outboxId: 'outbox-a',
        ),
        hasLength(1),
      );
      expect(await File(attachmentPath).readAsBytes(), [1, 2, 3]);
    });

    test(
      '401 expiry operation preserves offline outbox and attachments',
      () async {
        final storage = MemorySecureStorage()
          ..values.addAll({
            SecureStorageKeys.accessToken: 'opaque-token',
            'unrelated.setting': 'keep-me',
          });
        final repository = ControlledSessionRepository()
          ..result.complete(
            const SessionValidationResult.validated(
              serverUserId: 'server-user-a',
              serverRole: 'employee',
            ),
          );
        final container = createContainer(storage, repository);
        addTearDown(container.dispose);
        await waitForStatus(container, SessionStatus.authenticated);

        await container
            .read(sessionManagerProvider.notifier)
            .expireAfterUnauthorized(expectedServerUserId: 'server-user-a');

        expect(
          container.read(sessionManagerProvider).value?.status,
          SessionStatus.expired,
        );
        expect(storage.values, {'unrelated.setting': 'keep-me'});
        expect(await outbox.getById('server-user-a', 'outbox-a'), isNotNull);
        expect(
          await attachmentDao.listForOutbox(
            ownerUserId: 'server-user-a',
            outboxId: 'outbox-a',
          ),
          hasLength(1),
        );
        expect(await File(attachmentPath).readAsBytes(), [1, 2, 3]);
      },
    );
  });
}

ProviderContainer createContainer(
  MemorySecureStorage storage,
  SessionRepository repository, {
  DateTime Function()? now,
  bool seedEmployeeActivity = true,
}) {
  if (seedEmployeeActivity &&
      storage.values.containsKey(SecureStorageKeys.accessToken)) {
    storage.values.putIfAbsent(
      SecureStorageKeys.employeeSessionStartedAt,
      () => (now?.call() ?? DateTime.now()).toUtc().toIso8601String(),
    );
  }
  return ProviderContainer(
    overrides: [
      flutterSecureStorageProvider.overrideWithValue(storage),
      sessionRepositoryProvider.overrideWithValue(repository),
      if (now != null) sessionClockProvider.overrideWithValue(now),
    ],
  );
}

class FakeSessionClock {
  FakeSessionClock(this.now);

  DateTime now;

  void advance(Duration duration) => now = now.add(duration);
}

Future<SessionState> waitForStatus(
  ProviderContainer container,
  SessionStatus expectedStatus,
) async {
  final completer = Completer<SessionState>();
  final subscription = container.listen(sessionManagerProvider, (_, next) {
    final session = next is AsyncData<SessionState> ? next.value : null;
    if (session?.status == expectedStatus && !completer.isCompleted) {
      completer.complete(session!);
    }
  });
  final currentValue = container.read(sessionManagerProvider);
  final current = currentValue is AsyncData<SessionState>
      ? currentValue.value
      : null;
  if (current?.status == expectedStatus && !completer.isCompleted) {
    completer.complete(current!);
  }
  try {
    return await completer.future.timeout(const Duration(seconds: 3));
  } finally {
    subscription.close();
  }
}

class ControlledSessionRepository implements SessionRepository {
  final Completer<void> started = Completer<void>();
  final Completer<SessionValidationResult> result =
      Completer<SessionValidationResult>();
  Object? failure;
  int calls = 0;

  @override
  Future<SessionValidationResult> validateCurrentSession() async {
    calls++;
    if (!started.isCompleted) started.complete();
    if (failure case final error?) throw error;
    return result.future;
  }
}

class MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};
  Object? readFailure;
  Object? deleteFailure;
  Object? writeFailure;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (readFailure case final error?) throw error;
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (writeFailure case final error?) throw error;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (deleteFailure case final error?) throw error;
    values.remove(key);
  }
}
