import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/core/session/local_session_policy.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/session_repository.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_service.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_api.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_read_repository.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_pin_dialog.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_pos_placeholder_page.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_providers.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_standby_page.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_terminal_logout_dialog.dart';

void main() {
  test('cashier local session never expires by elapsed time', () {
    const policy = LocalSessionPolicy();
    expect(
      policy.isExpired(
        role: 'cashier',
        loginAt: DateTime.utc(2020, 1, 1),
        now: DateTime.utc(2026, 12, 3),
      ),
      isFalse,
    );
  });

  testWidgets(
    'Standby enables Mulai Shift only when store is open and standby',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cashierOwnerProvider.overrideWithValue('cashier-1'),
            cashierStoreStatusProvider.overrideWith(
              (ref, owner) async => CashierReadResult(
                data: const StoreOperationStatus(
                  isOpen: true,
                  operationalStatus: 'open',
                  operationMode: 'automatic',
                  openTime: '08:00:00',
                  closeTime: '23:00:00',
                ),
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 12, 3, 9),
              ),
            ),
            cashierCurrentShiftProvider.overrideWith(
              (ref, owner) async => CashierReadResult(
                data: const CashierShiftState(status: 'standby'),
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 12, 3, 9),
              ),
            ),
          ],
          child: const MaterialApp(home: CashierStandbyPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Toko Buka'), findsOneWidget);
      expect(find.text('Mode Standby Aktif'), findsOneWidget);
      final startShiftBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Mulai Shift'),
      );
      expect(startShiftBtn.onPressed, isNotNull);
    },
  );

  testWidgets(
    'Standby disables Mulai Shift when store is closed or unverified',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cashierOwnerProvider.overrideWithValue('cashier-1'),
            cashierStoreStatusProvider.overrideWith(
              (ref, owner) => Future.error(const NetworkException()),
            ),
            cashierCurrentShiftProvider.overrideWith(
              (ref, owner) async => CashierReadResult(
                data: const CashierShiftState(status: 'standby'),
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 12, 3, 9),
              ),
            ),
          ],
          child: const MaterialApp(home: CashierStandbyPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Status toko belum dapat diverifikasi'),
        findsOneWidget,
      );
      final startShiftBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Mulai Shift'),
      );
      expect(startShiftBtn.onPressed, isNull);
    },
  );

  testWidgets(
    'PIN dialog handles ambiguous schedule selection and open success',
    (tester) async {
      final fakeApi = _FakeCashierApi();
      fakeApi.ambiguousOnFirstOpen = true;
      CashierShiftState? opened;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [cashierApiProvider.overrideWithValue(fakeApi)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    opened = await showCashierPinDialog(context);
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('1'));
      await tester.tap(find.text('2'));
      await tester.tap(find.text('3'));
      await tester.tap(find.text('4'));
      await tester.pump();
      await tester.tap(find.text('Mulai Shift'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Jadwal Shift'), findsOneWidget);
      expect(find.text('Shift Pagi'), findsOneWidget);
      expect(find.text('Shift Sore'), findsOneWidget);

      await tester.tap(find.text('Shift Sore'));
      await tester.pumpAndSettle();

      expect(fakeApi.lastScheduleId, 12);
      expect(opened?.isActive, isTrue);
    },
  );

  testWidgets(
    'Protected terminal logout clears Cashier session on success and preserves it on failure',
    (tester) async {
      final storage = _MemorySecureStorage({
        SecureStorageKeys.accessToken: 'cashier-token',
        SecureStorageKeys.localRole: 'cashier',
        SecureStorageKeys.localUserId: 'cashier-1',
      });
      final fakeApi = _FakeCashierApi();
      fakeApi.logoutError = const ValidationException(
        errors: {},
        code: 'INVALID_SUPERVISOR_CREDENTIALS',
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageServiceProvider.overrideWithValue(storage),
            sessionRepositoryProvider.overrideWithValue(
              _FixedSessionRepo('cashier-1', 'cashier'),
            ),
            cashierApiProvider.overrideWithValue(fakeApi),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                ref.watch(sessionManagerProvider);
                container = ProviderScope.containerOf(context);
                return Scaffold(
                  body: ElevatedButton(
                    onPressed: () => showCashierTerminalLogoutDialog(context),
                    child: const Text('Logout'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        container.read(sessionManagerProvider).value?.status,
        SessionStatus.authenticated,
      );

      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Email Owner / Admin'),
        'employee@warkop.test',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'wrong',
      );
      await tester.tap(find.text('Verifikasi & Logout'));
      await tester.pumpAndSettle();

      expect(
        find.text('Email atau password Owner/Admin tidak valid.'),
        findsOneWidget,
      );
      expect(
        await storage.read(key: SecureStorageKeys.accessToken),
        'cashier-token',
      );
      expect(
        container.read(sessionManagerProvider).value?.status,
        SessionStatus.authenticated,
      );

      fakeApi.logoutError = null;
      await tester.enterText(
        find.widgetWithText(TextField, 'Email Owner / Admin'),
        'owner@warkop.test',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'secret123',
      );
      await tester.tap(find.text('Verifikasi & Logout'));
      await tester.pumpAndSettle();

      expect(await storage.read(key: SecureStorageKeys.accessToken), isNull);
      expect(
        container.read(sessionManagerProvider).value?.status,
        SessionStatus.unauthenticated,
      );
    },
  );

  testWidgets('Close shift confirms and calls closeShift API without logout', (
    tester,
  ) async {
    final fakeApi = _FakeCashierApi();
    final router = GoRouter(
      initialLocation: '/cashier/pos',
      routes: [
        GoRoute(
          path: '/cashier/pos',
          builder: (_, _) => const CashierPosPlaceholderPage(),
        ),
        GoRoute(
          path: '/cashier/standby',
          builder: (_, _) => const Scaffold(body: Text('Standby')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cashierOwnerProvider.overrideWithValue('cashier-1'),
          cashierApiProvider.overrideWithValue(fakeApi),
          cashierStoreStatusProvider.overrideWith(
            (ref, owner) async => CashierReadResult(
              data: const StoreOperationStatus(
                isOpen: true,
                operationalStatus: 'open',
              ),
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 12, 3),
            ),
          ),
          cashierCurrentShiftProvider.overrideWith(
            (ref, owner) async => CashierReadResult(
              data: const CashierShiftState(
                status: 'active',
                shift: CashierShift(
                  id: 7,
                  status: 'open',
                  startingCash: 100000,
                  totalSalesCash: 50000,
                  cashier: CashierOperator(
                    id: 2,
                    employeeCode: 'CK-02',
                    fullName: 'Budi Kasir',
                  ),
                ),
              ),
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 12, 3),
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Budi Kasir'), findsOneWidget);
    final closeShiftBtn = find.widgetWithText(FilledButton, 'Tutup Shift');
    await tester.ensureVisible(closeShiftBtn);
    await tester.pumpAndSettle();
    await tester.tap(closeShiftBtn);
    await tester.pumpAndSettle();
    expect(find.text('Tutup Shift Kasir'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Tutup Shift').last);
    await tester.pumpAndSettle();

    expect(fakeApi.closeCalled, isTrue);
    expect(find.text('Standby'), findsOneWidget);
  });
}

class _FakeCashierApi extends CashierApi {
  _FakeCashierApi()
    : super(
        ApiClient(
          config: const AppConfig(
            environment: AppEnvironment.development,
            apiBaseUrl: 'https://api.example.test/api',
          ),
          tokenProvider: () async => 'cashier-token',
        ),
      );

  bool ambiguousOnFirstOpen = false;
  int? lastScheduleId;
  Object? logoutError;
  bool closeCalled = false;

  @override
  Future<CashierShiftState> openShift({
    required String pinCode,
    int? scheduleId,
    int? startingCash,
    CancelToken? cancelToken,
  }) async {
    if (ambiguousOnFirstOpen && scheduleId == null) {
      ambiguousOnFirstOpen = false;
      throw const CashierAmbiguousScheduleException(
        schedules: [
          CashierScheduleOption(
            id: 11,
            shiftName: 'Shift Pagi',
            scheduleDate: '2026-12-03',
            startTime: '08:00:00',
            endTime: '15:00:00',
          ),
          CashierScheduleOption(
            id: 12,
            shiftName: 'Shift Sore',
            scheduleDate: '2026-12-03',
            startTime: '15:00:00',
            endTime: '23:00:00',
          ),
        ],
      );
    }
    lastScheduleId = scheduleId;
    return const CashierShiftState(
      status: 'active',
      shift: CashierShift(id: 10, status: 'open'),
    );
  }

  @override
  Future<CashierShiftState> closeShift({
    int? endingCash,
    CancelToken? cancelToken,
  }) async {
    closeCalled = true;
    return const CashierShiftState(status: 'standby');
  }

  @override
  Future<void> terminalLogout({
    required String email,
    required String password,
    CancelToken? cancelToken,
  }) async {
    if (logoutError != null) throw logoutError!;
  }
}

class _FixedSessionRepo implements SessionRepository {
  _FixedSessionRepo(this.userId, this.role);

  final String userId;
  final String role;

  @override
  Future<SessionValidationResult> validateCurrentSession() async =>
      SessionValidated(serverUserId: userId, serverRole: role);
}

class _MemorySecureStorage implements SecureStorageService {
  _MemorySecureStorage(this._data);

  final Map<String, String> _data;

  @override
  Future<void> delete({required String key}) async => _data.remove(key);

  @override
  Future<void> deleteAll() async => _data.clear();

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> write({required String key, required String value}) async =>
      _data[key] = value;
}
