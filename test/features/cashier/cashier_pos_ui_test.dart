import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_api.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_pos_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_read_repository.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_order_history_dialog.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_pos_page.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_providers.dart';

void main() {
  testWidgets('Tablet POS renders catalog + cart, confirms QRIS manually, and shows server result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeApi = _FakeUiCashierApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: _posOverrides(fakeApi: fakeApi, online: true),
        child: const MaterialApp(home: Scaffold(body: CashierPosPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kopi Hitam'), findsOneWidget);
    expect(find.text('Keranjang kosong. Pilih menu untuk memulai.'), findsOneWidget);

    await tester.tap(find.text('Kopi Hitam'));
    await tester.pumpAndSettle();
    expect(find.text('Keranjang (1)'), findsOneWidget);

    // Select QRIS and ensure transfer is not shown.
    expect(find.text('Transfer'), findsNothing);
    await tester.tap(find.text('QRIS'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kirim Pesanan'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Pembayaran QRIS'), findsOneWidget);

    await tester.tap(find.text('Sudah Diterima & Kirim'));
    await tester.pumpAndSettle();

    expect(fakeApi.createdOrders, 1);
    expect(find.text('Transaksi Berhasil'), findsOneWidget);
    expect(find.text('Rp 12000'), findsWidgets);
  });

  testWidgets('Offline state disables order submission with clear warning', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeApi = _FakeUiCashierApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: _posOverrides(fakeApi: fakeApi, online: false),
        child: const MaterialApp(home: Scaffold(body: CashierPosPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Pengiriman pesanan dinonaktifkan saat offline'),
      findsOneWidget,
    );
    await tester.tap(find.text('Kopi Hitam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Keranjang'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Lanjut Pembayaran'));
    await tester.pumpAndSettle();

    final submitBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Kirim Pesanan'),
    );
    expect(submitBtn.onPressed, isNull);
  });

  testWidgets('Order history dialog lists active shift orders and opens detail', (
    tester,
  ) async {
    final fakeApi = _FakeUiCashierApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: _posOverrides(fakeApi: fakeApi, online: true),
        child: const MaterialApp(
          home: Scaffold(body: CashierOrderHistoryDialog()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CKB-EMP01-03-12-26-XYZ999'), findsOneWidget);
    await tester.tap(find.text('CKB-EMP01-03-12-26-XYZ999'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Pesanan #55'), findsOneWidget);
    expect(find.text('1x Kopi Hitam'), findsOneWidget);
  });
}

List<Override> _posOverrides({
  required _FakeUiCashierApi fakeApi,
  required bool online,
}) {
  final now = DateTime(2026, 12, 3, 10);
  return [
    cashierOwnerProvider.overrideWithValue('cashier-1'),
    cashierApiProvider.overrideWithValue(fakeApi),
    connectivitySourceProvider.overrideWithValue(
      _FixedConnectivity(online),
    ),
    cashierCurrentShiftProvider.overrideWith(
      (ref, owner) async => CashierReadResult(
        data: const CashierShiftState(
          status: 'active',
          shift: CashierShift(
            id: 5,
            status: 'open',
            cashier: CashierOperator(
              id: 2,
              employeeCode: 'EMP01',
              fullName: 'Budi Kasir',
            ),
            schedule: CashierScheduleOption(
              id: 1,
              shiftName: 'Shift Pagi',
            ),
          ),
        ),
        source: CachedGetSource.network,
        cachedAt: now,
      ),
    ),
    cashierCategoriesProvider.overrideWith(
      (ref, owner) async => CashierReadResult(
        data: const [CashierCategory(id: 1, name: 'Kopi')],
        source: CachedGetSource.network,
        cachedAt: now,
      ),
    ),
    cashierProductsProvider.overrideWith(
      (ref, owner) async => CashierReadResult(
        data: const [
          CashierProduct(
            id: 1,
            categoryId: 1,
            name: 'Kopi Hitam',
            basePrice: 12000,
            isOrderable: true,
          ),
        ],
        source: online ? CachedGetSource.network : CachedGetSource.cache,
        cachedAt: now,
      ),
    ),
  ];
}

class _FixedConnectivity implements ConnectivitySource {
  _FixedConnectivity(this.online);

  final bool online;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => online
      ? [ConnectivityResult.wifi]
      : [ConnectivityResult.none];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _FakeUiCashierApi extends CashierApi {
  _FakeUiCashierApi()
    : super(
        ApiClient(
          config: const AppConfig(
            environment: AppEnvironment.development,
            apiBaseUrl: 'https://api.example.test/api',
          ),
          tokenProvider: () async => 'cashier-token',
        ),
      );

  int createdOrders = 0;

  @override
  Future<CashierOrderSubmissionResult> createOrder({
    required String invoiceCode,
    required CashierOrderType orderType,
    required CashierPaymentMethod paymentMethod,
    required List<CashierOrderRequestItem> items,
    CancelToken? cancelToken,
  }) async {
    createdOrders++;
    return CashierOrderSubmissionResult(
      order: CashierOrder(
        id: 88,
        invoiceCode: invoiceCode,
        cashierShiftId: 5,
        cashierNameSnapshot: 'Budi Kasir',
        storeNameSnapshot: 'Warkop Cak Kebo',
        status: 'completed',
        orderType: orderType.apiValue,
        paymentMethod: paymentMethod.apiValue,
        paymentStatus: 'paid',
        grossAmount: 12000,
        discountAmount: 0,
        finalAmount: 12000,
        items: const [
          CashierOrderItem(
            id: 1,
            productId: 1,
            productNameSnapshot: 'Kopi Hitam',
            quantity: 1,
            unitPrice: 12000,
            optionPrice: 0,
            subtotal: 12000,
            discountAmount: 0,
            finalSubtotal: 12000,
          ),
        ],
      ),
      replayed: false,
    );
  }

  @override
  Future<CashierOrderPage> getOrders({
    int page = 1,
    int perPage = 15,
    CancelToken? cancelToken,
  }) async {
    return const CashierOrderPage(
      data: [
        CashierOrder(
          id: 55,
          invoiceCode: 'CKB-EMP01-03-12-26-XYZ999',
          cashierShiftId: 5,
          cashierNameSnapshot: 'Budi Kasir',
          storeNameSnapshot: 'Warkop Cak Kebo',
          status: 'completed',
          orderType: 'dinein',
          paymentMethod: 'cash',
          paymentStatus: 'paid',
          grossAmount: 12000,
          discountAmount: 0,
          finalAmount: 12000,
        ),
      ],
      currentPage: 1,
      perPage: 15,
      total: 1,
      lastPage: 1,
      hasMore: false,
    );
  }

  @override
  Future<CashierOrder> getOrder(int orderId, {CancelToken? cancelToken}) async {
    return const CashierOrder(
      id: 55,
      invoiceCode: 'CKB-EMP01-03-12-26-XYZ999',
      cashierShiftId: 5,
      cashierNameSnapshot: 'Budi Kasir',
      storeNameSnapshot: 'Warkop Cak Kebo',
      status: 'completed',
      orderType: 'dinein',
      paymentMethod: 'cash',
      paymentStatus: 'paid',
      grossAmount: 12000,
      discountAmount: 0,
      finalAmount: 12000,
      items: [
        CashierOrderItem(
          id: 1,
          productId: 1,
          productNameSnapshot: 'Kopi Hitam',
          quantity: 1,
          unitPrice: 12000,
          optionPrice: 0,
          subtotal: 12000,
          discountAmount: 0,
          finalSubtotal: 12000,
        ),
      ],
    );
  }
}

