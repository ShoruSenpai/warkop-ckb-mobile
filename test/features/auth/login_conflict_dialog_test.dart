import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/features/auth/data/authentication_providers.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authentication_repository.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';
import 'package:warkop_ckb_mobile/features/auth/presentation/login_controller.dart';
import 'package:warkop_ckb_mobile/features/auth/presentation/login_page.dart';

void main() {
  testWidgets(
    'active session conflict popup lets user cancel or logout other device',
    (tester) async {
      final repository = _ConflictThenReplaceAuthRepository();
      final storage = _MemorySecureStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authenticationRepositoryProvider.overrideWithValue(repository),
            flutterSecureStorageProvider.overrideWithValue(storage),
            sessionManagerProvider.overrideWith(_UnauthenticatedSessionManager.new),
          ],
          child: const MaterialApp(home: LoginPage()),
        ),
      );

      await _fillAndSubmitLogin(tester);

      expect(find.text('Akun Aktif di Perangkat Lain'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(find.text('Akun Aktif di Perangkat Lain'), findsNothing);
      expect(repository.submittedCredentials, hasLength(1));
      expect(repository.submittedCredentials.first.replaceSession, isNull);

      final submitBtn2 = find.widgetWithText(FilledButton, 'Masuk');
      await tester.ensureVisible(submitBtn2);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn2);
      await tester.pumpAndSettle();
      expect(find.text('Akun Aktif di Perangkat Lain'), findsOneWidget);

      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(repository.submittedCredentials, hasLength(3));
      expect(repository.submittedCredentials[2].replaceSession, isTrue);
      expect(find.text('Akun Aktif di Perangkat Lain'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  test('logout is blocked when network connectivity is offline', () async {
    final repository = _ConflictThenReplaceAuthRepository();
    final container = ProviderContainer(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(repository),
        flutterSecureStorageProvider.overrideWithValue(_MemorySecureStorage()),
        connectivitySourceProvider.overrideWithValue(
          _StaticConnectivitySource([ConnectivityResult.none]),
        ),
      ],
    );
    addTearDown(container.dispose);

    final sub = container.listen(networkConnectivityStatusProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(networkConnectivityStatusProvider.future);
    final result = await container
        .read(loginControllerProvider.notifier)
        .logout();

    expect(result, isFalse);
    expect(repository.logoutCalls, 0);
    expect(
      container.read(loginControllerProvider).errorMessage,
      'Logout hanya dapat dilakukan saat terhubung ke internet.',
    );
  });
}

Future<void> _fillAndSubmitLogin(WidgetTester tester) async {
  await tester.enterText(
    find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Email',
    ),
    'employee@example.test',
  );
  await tester.enterText(
    find.byWidgetPredicate(
      (widget) => widget is TextField && widget.obscureText,
    ),
    'test-only-password',
  );
  final submitBtn = find.widgetWithText(FilledButton, 'Masuk');
  await tester.ensureVisible(submitBtn);
  await tester.pumpAndSettle();
  await tester.tap(submitBtn);
  await tester.pumpAndSettle();
}

final class _ConflictThenReplaceAuthRepository
    implements AuthenticationRepository {
  final List<LoginCredentials> submittedCredentials = [];
  int logoutCalls = 0;

  @override
  Future<AuthenticatedUser> login(LoginCredentials credentials) async {
    submittedCredentials.add(credentials);
    if (credentials.replaceSession != true) {
      throw const ConflictException(code: 'ACTIVE_SESSION_EXISTS');
    }
    return AuthenticatedUser(
      id: '42',
      username: 'employee',
      email: 'employee@example.test',
      role: AccountRole.fromServerValue('employee'),
    );
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
  }
}

class _StaticConnectivitySource implements ConnectivitySource {
  _StaticConnectivitySource(this.results);

  final List<ConnectivityResult> results;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => results;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _MemorySecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> values = {};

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
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }
}

final class _UnauthenticatedSessionManager extends SessionManager {
  @override
  Future<SessionState> build() async =>
      SessionState(status: SessionStatus.unauthenticated);

  @override
  Future<void> establishAfterLogin({
    required String serverUserId,
    required String serverRole,
  }) async {
    state = AsyncData(
      SessionState(
        status: SessionStatus.authenticated,
        serverUserId: serverUserId,
        serverRole: serverRole,
        serverValidated: true,
      ),
    );
  }
}

