import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/features/auth/data/authentication_providers.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authentication_repository.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';
import 'package:warkop_ckb_mobile/features/employee/profile/presentation/employee_profile_page.dart';

void main() {
  testWidgets(
    'Profile logout button confirms and clears only session token when online',
    (tester) async {
      final storage = _MemorySecureStorage()
        ..values[SecureStorageKeys.accessToken] = 'token-123'
        ..values[SecureStorageKeys.localRole] = 'employee'
        ..values[SecureStorageKeys.localUserId] = '42'
        ..values[SecureStorageKeys.employeeSessionStartedAt] = DateTime.now()
            .toUtc()
            .toIso8601String();
      final authRepo = _FakeAuthRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            flutterSecureStorageProvider.overrideWithValue(storage),
            authenticationRepositoryProvider.overrideWithValue(authRepo),
            connectivitySourceProvider.overrideWithValue(
              _StaticConnectivitySource([ConnectivityResult.wifi]),
            ),
            employeeReadOwnerProvider.overrideWithValue('42'),
            employeeProfileReadProvider.overrideWith(
              (ref, owner) async => EmployeeReadResult(
                data: const {
                  'employee': {'full_name': 'Priscilla', 'position': 'Barista'},
                  'account': {'role': 'employee', 'username': 'priscilla'},
                },
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 11, 30),
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: EmployeeProfilePage())),
        ),
      );
      await tester.pumpAndSettle();

      final logoutButton = find.widgetWithText(OutlinedButton, 'Keluar');
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.ensureVisible(logoutButton);
      await tester.pumpAndSettle();
      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      expect(find.text('Keluar dari akun?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
      await tester.pumpAndSettle();

      expect(authRepo.logoutCalls, 1);
      expect(storage.values.containsKey(SecureStorageKeys.accessToken), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Profile disables logout button when device is offline', (
    tester,
  ) async {
    final authRepo = _FakeAuthRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authenticationRepositoryProvider.overrideWithValue(authRepo),
          connectivitySourceProvider.overrideWithValue(
            _StaticConnectivitySource([ConnectivityResult.none]),
          ),
          employeeReadOwnerProvider.overrideWithValue('42'),
          employeeProfileReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: const {
                'employee': {'full_name': 'Priscilla', 'position': 'Barista'},
                'account': {'role': 'employee', 'username': 'priscilla'},
              },
              source: CachedGetSource.cache,
              cachedAt: DateTime(2026, 11, 30),
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: EmployeeProfilePage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Logout hanya dapat dilakukan saat terhubung ke internet.'),
      findsOneWidget,
    );
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Keluar'),
    );
    expect(button.onPressed, isNull);
    expect(authRepo.logoutCalls, 0);
    expect(tester.takeException(), isNull);
  });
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

class _FakeAuthRepository implements AuthenticationRepository {
  int logoutCalls = 0;

  @override
  Future<AuthenticatedUser> login(LoginCredentials credentials) async =>
      AuthenticatedUser(
        id: '42',
        username: 'priscilla',
        email: 'priscilla@example.test',
        role: AccountRole.fromServerValue('employee'),
      );

  @override
  Future<void> logout() async {
    logoutCalls++;
  }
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
