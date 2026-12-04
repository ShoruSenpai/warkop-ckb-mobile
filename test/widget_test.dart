import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/app.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/local_session_policy.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/app/router/app_router.dart';
import 'package:warkop_ckb_mobile/app/navigation/workspace_shell.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_read_repository.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_providers.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';

void main() {
  for (final role in ['admin', 'owner']) {
    testWidgets('$role cannot open a mobile workspace', (tester) async {
      final container = _roleContainer(role);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const WarkopCakKeboApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EmployeeStyleShell), findsNothing);
      expect(find.byType(CashierShell), findsNothing);
      expect(find.text('Akses belum tersedia'), findsOneWidget);
    });
  }

  testWidgets('Cashier opens its separate shell on Rest / Standby', (
    tester,
  ) async {
    final container = _roleContainer('cashier');
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WarkopCakKeboApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CashierShell), findsOneWidget);
    expect(find.text('Rest / Standby'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('guards routes on login, logout, and browser back navigation', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 11, 29, 8);
    final storage = _MemorySecureStorage();
    final container = ProviderContainer(
      overrides: [
        flutterSecureStorageProvider.overrideWithValue(storage),
        sessionClockProvider.overrideWithValue(() => now),
        connectivitySourceProvider.overrideWithValue(
          _OfflineConnectivitySource(),
        ),
        ..._employeeReadOverrides(),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WarkopCakKeboApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsOneWidget);

    final sessions = container.read(sessionManagerProvider.notifier);
    await sessions.establishAfterLogin(
      serverUserId: 'employee-1',
      serverRole: 'employee',
    );
    await tester.pumpAndSettle();
    expect(find.text('Halo, selamat datang'), findsOneWidget);

    final sessionStartedAt =
        storage.values[SecureStorageKeys.employeeSessionStartedAt];
    now = now.add(const Duration(minutes: 1));
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(
      storage.values[SecureStorageKeys.employeeSessionStartedAt],
      sessionStartedAt,
    );

    container.read(appRouterProvider).go('/login');
    await tester.pumpAndSettle();
    expect(find.text('Halo, selamat datang'), findsOneWidget);

    await sessions.logout();
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsOneWidget);
    final router = container.read(appRouterProvider);
    expect(router.canPop(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Employee routes render GET pages in the shared shell', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionManagerProvider.overrideWith(PreviewSessionManager.new),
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
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Presensi'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Jadwal hari ini'), findsOneWidget);
    expect(find.text('Presensi hari ini'), findsOneWidget);

    await tester.tap(find.text('Presensi'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat presensi'), findsOneWidget);
    expect(find.text('Check-in'), findsNothing);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Data karyawan'), findsOneWidget);
    expect(find.text('Data akun'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal hari ini'), findsOneWidget);
  });

  testWidgets('renders the workspace navigation rail on tablet size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionManagerProvider.overrideWith(PreviewSessionManager.new),
          connectivitySourceProvider.overrideWithValue(
            _OfflineConnectivitySource(),
          ),
          ..._employeeReadOverrides(),
        ],
        child: const WarkopCakKeboApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Presensi'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    tester.view.physicalSize = const Size(1024, 800);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Presensi'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits the navigation and preview at a compact phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionManagerProvider.overrideWith(PreviewSessionManager.new),
          connectivitySourceProvider.overrideWithValue(
            _OfflineConnectivitySource(),
          ),
        ],
        child: const WarkopCakKeboApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Presensi'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

List<dynamic> _employeeReadOverrides() {
  final cachedAt = DateTime(2026, 11, 29, 9, 15);
  return [
    employeeProfileReadProvider.overrideWith((ref, owner) async {
      return EmployeeReadResult(
        data: {
          'employee': {
            'employee_code': 'EMP-10',
            'full_name': 'Priscilla',
            'position': 'Barista',
            'phone_number': '08123456789',
            'is_active': true,
          },
          'account': {
            'username': 'pricil',
            'email': 'pricil@example.test',
            'role': 'employee',
          },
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

class PreviewSessionManager extends SessionManager {
  @override
  Future<SessionState> build() async => SessionState(
    status: SessionStatus.authenticated,
    serverUserId: 'preview-user',
    serverRole: 'employee',
  );
}

ProviderContainer _roleContainer(String role) => ProviderContainer(
  overrides: [
    sessionManagerProvider.overrideWith(() => ResolvedSessionManager(role)),
    connectivitySourceProvider.overrideWithValue(_OfflineConnectivitySource()),
    cashierStoreStatusProvider.overrideWith((ref, owner) async {
      return CashierReadResult(
        data: const StoreOperationStatus(
          isOpen: true,
          operationalStatus: 'open',
        ),
        source: CachedGetSource.network,
        cachedAt: DateTime(2026, 12, 3),
      );
    }),
    cashierCurrentShiftProvider.overrideWith((ref, owner) async {
      return CashierReadResult(
        data: const CashierShiftState(status: 'standby'),
        source: CachedGetSource.network,
        cachedAt: DateTime(2026, 12, 3),
      );
    }),
  ],
);

class ResolvedSessionManager extends SessionManager {
  ResolvedSessionManager(this.role);

  final String role;

  @override
  Future<SessionState> build() async => SessionState(
    status: SessionStatus.authenticated,
    serverUserId: 'test-user',
    serverRole: role,
  );
}

class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};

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
