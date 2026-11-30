import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:warkop_ckb_mobile/app/app.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/session_repository.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';

void main() {
  testWidgets('root app validates a stored token before opening its route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = MemorySecureStorage()
      ..values[SecureStorageKeys.accessToken] = 'opaque-token'
      ..values[SecureStorageKeys.employeeSessionStartedAt] = DateTime.now()
          .toUtc()
          .toIso8601String();
    final repository = StartupSessionRepository();
    final container = ProviderContainer(
      overrides: [
        flutterSecureStorageProvider.overrideWithValue(storage),
        sessionRepositoryProvider.overrideWithValue(repository),
        connectivitySourceProvider.overrideWithValue(
          _OnlineConnectivitySource(),
        ),
        ..._employeeReadOverrides(),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WarkopCakKeboApp(),
      ),
    );
    await _pumpUntilStatus(tester, container, SessionStatus.authenticated);
    await tester.pump();
    await tester.pump();

    expect(repository.calls, 1);
    expect(
      container.read(sessionManagerProvider).value?.status,
      SessionStatus.authenticated,
    );
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('Halo, selamat datang'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'reopens Employee read workspace offline within the local 1440-minute window',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = MemorySecureStorage()
        ..values.addAll({
          SecureStorageKeys.accessToken: 'opaque-token',
          SecureStorageKeys.localRole: 'employee',
          SecureStorageKeys.localUserId: 'server-user-offline',
          SecureStorageKeys.employeeSessionStartedAt: DateTime.now()
              .toUtc()
              .toIso8601String(),
        });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            flutterSecureStorageProvider.overrideWithValue(storage),
            connectivitySourceProvider.overrideWithValue(
              _OfflineConnectivitySource(),
            ),
            ..._employeeReadOverrides(),
          ],
          child: const WarkopCakKeboApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Halo, selamat datang'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(
        find.text('Validitas token server belum dapat diverifikasi'),
        findsOneWidget,
      );
      expect(storage.values[SecureStorageKeys.accessToken], 'opaque-token');
    },
  );
}

List<dynamic> _employeeReadOverrides() {
  final cachedAt = DateTime(2026, 11, 29, 9, 15);
  return [
    employeeProfileReadProvider.overrideWith((ref, owner) async {
      return EmployeeReadResult(
        data: {
          'employee': {'full_name': 'Test Employee'},
          'account': {'role': 'employee'},
        },
        source: CachedGetSource.network,
        cachedAt: cachedAt,
      );
    }),
    employeeTodayScheduleReadProvider.overrideWith((ref, owner) async {
      return EmployeeReadResult(
        data: const [],
        source: CachedGetSource.network,
        cachedAt: cachedAt,
      );
    }),
    employeeTodayAttendanceReadProvider.overrideWith((ref, owner) async {
      return EmployeeReadResult(
        data: const [],
        source: CachedGetSource.network,
        cachedAt: cachedAt,
      );
    }),
    employeeAttendanceHistoryReadProvider.overrideWith((ref, owner) async {
      return EmployeeReadResult(
        data: const EmployeeApiPage(data: [], links: {}, meta: {}),
        source: CachedGetSource.network,
        cachedAt: cachedAt,
      );
    }),
  ];
}

class _OfflineConnectivitySource implements ConnectivitySource {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.none,
  ];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _OnlineConnectivitySource implements ConnectivitySource {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.wifi,
  ];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class StartupSessionRepository implements SessionRepository {
  int calls = 0;

  @override
  Future<SessionValidationResult> validateCurrentSession() async {
    calls++;
    return const SessionValidationResult.validated(
      serverUserId: 'server-user-startup',
      serverRole: 'employee',
    );
  }
}

Future<void> _pumpUntilStatus(
  WidgetTester tester,
  ProviderContainer container,
  SessionStatus expected,
) async {
  for (var frame = 0; frame < 30; frame++) {
    if (container.read(sessionManagerProvider).value?.status == expected) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(container.read(sessionManagerProvider).value?.status, expected);
}

class MemorySecureStorage extends FlutterSecureStorage {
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
