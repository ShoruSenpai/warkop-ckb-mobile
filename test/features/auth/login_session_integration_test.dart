import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/local_session_policy.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/features/auth/data/authentication_providers.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authentication_repository.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';
import 'package:warkop_ckb_mobile/features/auth/presentation/login_controller.dart';

void main() {
  test(
    'Employee login starts the absolute local session window at accepted login',
    () async {
      final clock = DateTime.utc(2026, 11, 29, 8);
      final storage = _MemorySecureStorage();
      final container = _createContainer(
        role: 'employee',
        storage: storage,
        now: () => clock,
      );
      addTearDown(container.dispose);
      await container.read(sessionManagerProvider.future);

      final user = await container
          .read(loginControllerProvider.notifier)
          .login(_credentials);

      expect(user?.role.serverValue, 'employee');
      expect(
        storage.values[SecureStorageKeys.employeeSessionStartedAt],
        clock.toIso8601String(),
      );
      expect(
        container.read(sessionManagerProvider).value?.localExpiresAt,
        clock.add(const Duration(minutes: 1440)),
      );
    },
  );

  test(
    'successful login establishes server identity and role in SessionManager',
    () async {
      final container = _createContainer();
      addTearDown(container.dispose);

      final user = await container
          .read(loginControllerProvider.notifier)
          .login(_credentials);
      final session = container.read(sessionManagerProvider).value;

      expect(user?.id, 'user-9');
      expect(session?.status, SessionStatus.authenticated);
      expect(session?.serverUserId, 'user-9');
      expect(session?.serverRole, 'cashier');
      expect(session?.localExpiresAt, isNull);
    },
  );

  for (final role in ['admin', 'owner', 'auditor']) {
    test('$role login is denied without local auth metadata', () async {
      final storage = _MemorySecureStorage();
      final container = _createContainer(role: role, storage: storage);
      addTearDown(container.dispose);
      await container.read(sessionManagerProvider.future);

      final user = await container
          .read(loginControllerProvider.notifier)
          .login(_credentials);

      expect(user, isNull);
      expect(
        container.read(sessionManagerProvider).value?.status,
        SessionStatus.unauthenticated,
      );
      expect(storage.values, isEmpty);
    });
  }

  test('confirmed logout clears authentication state', () async {
    final container = _createContainer();
    addTearDown(container.dispose);
    await container.read(loginControllerProvider.notifier).login(_credentials);

    expect(
      await container.read(loginControllerProvider.notifier).logout(),
      isTrue,
    );
    expect(
      container.read(sessionManagerProvider).value?.status,
      SessionStatus.unauthenticated,
    );
  });
}

ProviderContainer _createContainer({
  String role = 'cashier',
  _MemorySecureStorage? storage,
  DateTime Function()? now,
}) => ProviderContainer(
  overrides: [
    flutterSecureStorageProvider.overrideWithValue(
      storage ?? _MemorySecureStorage(),
    ),
    authenticationRepositoryProvider.overrideWithValue(
      _AuthenticationRepository(role),
    ),
    if (now != null) sessionClockProvider.overrideWithValue(now),
  ],
);

const _credentials = LoginCredentials(
  email: 'cashier@example.test',
  password: 'test-only-password',
  deviceName: 'mobile',
);

final class _AuthenticationRepository implements AuthenticationRepository {
  _AuthenticationRepository(this.role);

  final String role;

  @override
  Future<AuthenticatedUser> login(LoginCredentials credentials) async =>
      AuthenticatedUser(
        id: 'user-9',
        username: 'kasir',
        email: credentials.email,
        role: AccountRole.fromServerValue(role),
      );

  @override
  Future<void> logout() async {}
}

final class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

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
  }) async => values.remove(key);
}
