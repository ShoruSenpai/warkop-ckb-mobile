import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart' as app_errors;
import 'package:warkop_ckb_mobile/features/auth/data/authentication_providers.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authentication_repository.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';
import 'package:warkop_ckb_mobile/features/auth/presentation/login_controller.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';

void main() {
  test('keeps login state submitting until the repository completes', () async {
    final repository = _FakeAuthenticationRepository();
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(loginControllerProvider.notifier);
    repository.result = Completer<AuthenticatedUser>();

    final login = controller.login(_credentials);

    expect(container.read(loginControllerProvider).isSubmitting, isTrue);
    repository.result!.complete(_user);
    expect(await login, same(_user));
    expect(container.read(loginControllerProvider).isSubmitting, isFalse);
    expect(container.read(loginControllerProvider).errorMessage, isNull);
  });

  test('maps login credential rejection to a safe form message', () async {
    final repository = _FakeAuthenticationRepository()
      ..failure = const app_errors.UnauthorizedException(
        code: 'PRIVATE_SERVER_DETAIL',
      );
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(loginControllerProvider.notifier);

    final result = await controller.login(_credentials);

    expect(result, isNull);
    expect(
      container.read(loginControllerProvider).errorMessage,
      'Email atau kata sandi tidak sesuai.',
    );
    expect(
      container.read(loginControllerProvider).errorMessage,
      isNot(contains('PRIVATE_SERVER_DETAIL')),
    );
  });

  test(
    'maps active-device conflict without exposing server response text',
    () async {
      final repository = _FakeAuthenticationRepository()
        ..failure = const app_errors.ConflictException(
          code: 'ACTIVE_SESSION_EXISTS',
        );
      final container = ProviderContainer(
        overrides: [
          authenticationRepositoryProvider.overrideWithValue(repository),
          flutterSecureStorageProvider.overrideWithValue(
            _MemorySecureStorage(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(loginControllerProvider.notifier)
          .login(_credentials);

      expect(
        container.read(loginControllerProvider).errorMessage,
        'Akun sedang digunakan pada perangkat lain.',
      );
    },
  );

  test('maps transport failure to a user-safe message', () async {
    final repository = _FakeAuthenticationRepository()
      ..failure = const app_errors.NetworkException();
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(loginControllerProvider.notifier).login(_credentials);

    expect(
      container.read(loginControllerProvider).errorMessage,
      'Tidak dapat terhubung ke server. Periksa koneksi internet.',
    );
  });

  test('resets the previous error before a new login attempt', () async {
    final repository = _FakeAuthenticationRepository()
      ..failure = const app_errors.TimeoutException();
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(loginControllerProvider.notifier);

    await controller.login(_credentials);
    expect(container.read(loginControllerProvider).errorMessage, isNotNull);

    repository.failure = null;
    repository.user = _user;
    await controller.login(_credentials);

    expect(container.read(loginControllerProvider).errorMessage, isNull);
  });

  test('returns from logout only after the repository confirms it', () async {
    final repository = _FakeAuthenticationRepository();
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
      ],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(loginControllerProvider.notifier)
        .logout();

    expect(result, isTrue);
    expect(repository.logoutCalls, 1);
    expect(container.read(loginControllerProvider).errorMessage, isNull);
  });

  test('does not expose a raw logout failure', () async {
    final repository = _FakeAuthenticationRepository()
      ..logoutFailure = Exception('private server detail');
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
      ],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(loginControllerProvider.notifier)
        .logout();
    final message = container.read(loginControllerProvider).errorMessage;

    expect(result, isFalse);
    expect(message, 'Logout tidak dapat dikonfirmasi. Coba lagi.');
    expect(message, isNot(contains('private server detail')));
  });
}

const _credentials = LoginCredentials(
  email: 'employee@example.test',
  password: 'fake-password-value',
  deviceName: 'mobile',
);

final _user = AuthenticatedUser(
  id: '42',
  username: 'dewi',
  email: 'employee@example.test',
  role: AccountRole.fromServerValue('employee'),
);

class _FakeAuthenticationRepository implements AuthenticationRepository {
  Object? failure;
  AuthenticatedUser? user;
  Completer<AuthenticatedUser>? result;
  int logoutCalls = 0;
  Object? logoutFailure;

  @override
  Future<AuthenticatedUser> login(LoginCredentials credentials) {
    if (failure case final error?) return Future.error(error);
    if (result case final pending?) return pending.future;
    return Future.value(user ?? _user);
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    if (logoutFailure case final error?) throw error;
  }
}

class _MemorySecureStorage extends FlutterSecureStorage {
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
