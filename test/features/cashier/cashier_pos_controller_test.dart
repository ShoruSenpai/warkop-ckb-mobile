import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_api.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_pos_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_pos_controller.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_providers.dart';

void main() {
  const kopi = CashierProduct(
    id: 1,
    name: 'Kopi Susu',
    basePrice: 15000,
    isOrderable: true,
    optionGroups: [
      CashierOptionGroup(
        id: 10,
        groupName: 'Ukuran',
        isRequired: true,
        maxChoices: 1,
        values: [
          CashierOptionValue(id: 101, optionName: 'Regular', extraPrice: 0),
          CashierOptionValue(id: 102, optionName: 'Large', extraPrice: 5000),
        ],
      ),
    ],
  );

  const soldOut = CashierProduct(
    id: 2,
    name: 'Roti Habis',
    basePrice: 12000,
    isOrderable: false,
  );

  test('cart distinguishes variants, prevents non-orderable, and validates options', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ctrl = container.read(cashierPosControllerProvider.notifier);

    expect(ctrl.addProduct(soldOut), isFalse);
    expect(container.read(cashierPosControllerProvider).lines, isEmpty);

    expect(
      CashierPosController.validateVariantSelection(kopi, const {}),
      isNotNull,
    );
    expect(
      CashierPosController.validateVariantSelection(kopi, {
        10: const [
          CashierOptionValue(id: 101, optionName: 'Regular', extraPrice: 0),
          CashierOptionValue(id: 102, optionName: 'Large', extraPrice: 5000),
        ],
      }),
      isNotNull,
    );

    ctrl.addProduct(kopi, selectedOptions: [kopi.optionGroups.first.values[0]]);
    ctrl.addProduct(kopi, selectedOptions: [kopi.optionGroups.first.values[1]]);

    final state = container.read(cashierPosControllerProvider);
    expect(state.lines.length, 2);
    expect(state.estimatedSubtotal, 35000);

    ctrl.updateQuantity(state.lines.first.lineId, 2);
    expect(container.read(cashierPosControllerProvider).estimatedSubtotal, 50000);

    ctrl.removeLine(state.lines.last.lineId);
    expect(container.read(cashierPosControllerProvider).lines.length, 1);
  });

  test('timeout preserves invoice, payload, cash input, locks cart, and retries cleanly', () async {
    final fakeApi = _FakePosApi();
    fakeApi.throwTimeoutOnNext = true;
    fakeApi.serverFinalAmount = 19000;

    final container = ProviderContainer(
      overrides: [
        cashierApiProvider.overrideWithValue(fakeApi),
        serverTimeProvider.overrideWith(_FixedTime.new),
      ],
    );
    addTearDown(container.dispose);
    final ctrl = container.read(cashierPosControllerProvider.notifier);

    ctrl.addProduct(kopi, selectedOptions: [kopi.optionGroups.first.values[0]]);
    ctrl.setOrderType(CashierOrderType.takeaway);
    ctrl.setPaymentMethod(CashierPaymentMethod.cash);
    ctrl.setCashReceived(25000);

    final firstAttempt = await ctrl.submitOrder(employeeCode: 'EMP01');
    expect(firstAttempt, isNull);

    final afterTimeout = container.read(cashierPosControllerProvider);
    expect(afterTimeout.isOutcomeUnknown, isTrue);
    expect(afterTimeout.isCartLocked, isTrue);
    expect(afterTimeout.cashReceived, 25000);
    final firstInvoice = afterTimeout.pendingInvoiceCode;
    expect(firstInvoice, isNotNull);

    // Cart cannot be modified while outcome is unknown.
    expect(
      ctrl.addProduct(kopi, selectedOptions: [kopi.optionGroups.first.values[1]]),
      isFalse,
    );

    // Retry uses exact same invoice and computes change from server final_amount (19000).
    fakeApi.throwTimeoutOnNext = false;
    final retryResult = await ctrl.submitOrder(employeeCode: 'EMP01');
    expect(retryResult, isNotNull);
    expect(fakeApi.submittedInvoices, [firstInvoice, firstInvoice]);
    expect(fakeApi.lastOrderType, CashierOrderType.takeaway);

    final afterSuccess = container.read(cashierPosControllerProvider);
    expect(afterSuccess.lastCashChange, 6000); // 25000 - 19000 (server finalAmount)
    expect(afterSuccess.cashReceived, isNull);
    expect(afterSuccess.lines, isEmpty);
    expect(afterSuccess.isOutcomeUnknown, isFalse);
  });
}

class _FixedTime extends ServerTimeNotifier {
  @override
  DateTime? build() => DateTime.utc(2026, 12, 3, 5);
}

class _FakePosApi extends CashierApi {
  _FakePosApi()
    : super(
        ApiClient(
          config: const AppConfig(
            environment: AppEnvironment.development,
            apiBaseUrl: 'https://api.example.test/api',
          ),
          tokenProvider: () async => 'cashier-token',
        ),
      );

  bool throwTimeoutOnNext = false;
  int serverFinalAmount = 15000;
  final List<String> submittedInvoices = [];
  CashierOrderType? lastOrderType;

  @override
  Future<CashierOrderSubmissionResult> createOrder({
    required String invoiceCode,
    required CashierOrderType orderType,
    required CashierPaymentMethod paymentMethod,
    required List<CashierOrderRequestItem> items,
    CancelToken? cancelToken,
  }) async {
    submittedInvoices.add(invoiceCode);
    lastOrderType = orderType;
    if (throwTimeoutOnNext) {
      throw const TimeoutException();
    }
    return CashierOrderSubmissionResult(
      order: CashierOrder(
        id: 100,
        invoiceCode: invoiceCode,
        cashierShiftId: 1,
        cashierNameSnapshot: 'Kasir',
        storeNameSnapshot: 'Warkop Cak Kebo',
        status: 'completed',
        orderType: orderType.apiValue,
        paymentMethod: paymentMethod.apiValue,
        paymentStatus: 'paid',
        grossAmount: serverFinalAmount,
        discountAmount: 0,
        finalAmount: serverFinalAmount,
      ),
      replayed: false,
    );
  }
}

