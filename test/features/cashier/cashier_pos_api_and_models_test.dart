import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_api.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_invoice_generator.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_pos_models.dart';

void main() {
  const config = AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'https://api.example.test/api',
  );

  test('CashierInvoiceGenerator uses Asia/Jakarta date and 6-char suffix', () {
    // 2026-12-03 20:00 UTC == 2026-12-04 03:00 WIB
    final invoice = CashierInvoiceGenerator.generate(
      employeeCode: 'EMP001',
      nowUtc: DateTime.utc(2026, 12, 3, 20, 0),
    );
    expect(
      RegExp(r'^CKB-EMP001-04-12-26-[A-Z0-9]{6}$').hasMatch(invoice),
      isTrue,
    );

    final second = CashierInvoiceGenerator.generate(
      employeeCode: 'EMP001',
      nowUtc: DateTime.utc(2026, 12, 3, 20, 0),
    );
    expect(second, isNot(invoice));
  });

  test('parses categories, products, options, and availability', () async {
    final adapter = _MockAdapter((options) {
      if (options.uri.path == '/api/categories') {
        return _jsonResponse(200, {
          'success': true,
          'data': [
            {'id': 1, 'name': 'Kopi'},
            {'id': 2, 'name': 'Snack'},
          ],
        });
      }
      if (options.uri.path == '/api/products') {
        return _jsonResponse(200, {
          'success': true,
          'data': [
            {
              'id': 10,
              'category_id': 1,
              'category': {'id': 1, 'name': 'Kopi'},
              'name': 'Es Kopi Susu',
              'base_price': 18000,
              'base_unit': 'pcs',
              'stock': 12,
              'stock_type': 'recipe',
              'status': 'available',
              'is_orderable': true,
              'is_recommended': true,
              'option_groups': [
                {
                  'id': 3,
                  'group_name': 'Suhu',
                  'is_required': true,
                  'max_choices': 1,
                  'values': [
                    {'id': 5, 'option_name': 'Es', 'extra_price': 2000},
                  ],
                },
              ],
            },
            {
              'id': 11,
              'category_id': 2,
              'name': 'Roti Bakar',
              'base_price': 15000,
              'stock': 0,
              'stock_type': 'static',
              'status': 'sold_out',
              'is_orderable': false,
              'option_groups': [],
            },
          ],
        });
      }
      throw StateError('Unexpected path ${options.uri.path}');
    });

    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'cashier-token',
      adapter: adapter,
    );
    final api = CashierApi(client);

    final categories = await api.getCategories();
    final products = await api.getProducts();

    expect(categories.length, 2);
    expect(categories.first.name, 'Kopi');
    expect(products.length, 2);
    expect(products.first.isOrderable, isTrue);
    expect(products.first.isRecommended, isTrue);
    expect(products.first.optionGroups.single.isRequired, isTrue);
    expect(products.first.optionGroups.single.values.single.extraPrice, 2000);
    expect(products.last.isOrderable, isFalse);
    client.close();
  });

  test('createOrder handles 201 Created, 200 Replay, and 409 INVOICE_CODE_REUSED without sending cash fields', () async {
    var mode = 'created';
    Map<String, Object?>? lastBody;

    final adapter = _MockAdapter((options) {
      lastBody = Map<String, Object?>.from(options.data as Map);
      if (mode == 'reused') {
        return _jsonResponse(409, {
          'success': false,
          'code': 'INVOICE_CODE_REUSED',
        });
      }
      final statusCode = mode == 'created' ? 201 : 200;
      return _jsonResponse(statusCode, {
        'success': true,
        'replayed': mode == 'replay',
        'data': {
          'id': 77,
          'invoice_code': lastBody!['invoice_code'],
          'cashier_shift_id': 5,
          'cashier_name_snapshot': 'Budi',
          'store_name_snapshot': 'Warkop Cak Kebo',
          'status': 'completed',
          'order_type': 'dinein',
          'payment_method': 'cash',
          'payment_status': 'paid',
          'gross_amount': 20000,
          'discount_amount': 0,
          'final_amount': 20000,
          'items': [
            {
              'id': 1,
              'product_id': 10,
              'product_name_snapshot': 'Es Kopi Susu',
              'variant_summary_snapshot': 'Suhu: Es',
              'quantity': 1,
              'unit_price': 18000,
              'option_price': 2000,
              'subtotal': 20000,
              'discount_amount': 0,
              'final_subtotal': 20000,
              'options': [],
            },
          ],
        },
      });
    });

    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'cashier-token',
      adapter: adapter,
    );
    final api = CashierApi(client);

    final created = await api.createOrder(
      invoiceCode: 'CKB-EMP01-03-12-26-ABC123',
      orderType: CashierOrderType.dinein,
      paymentMethod: CashierPaymentMethod.cash,
      items: const [
        CashierOrderRequestItem(
          productId: 10,
          quantity: 1,
          optionValueIds: [5],
        ),
      ],
    );
    expect(created.replayed, isFalse);
    expect(created.order.id, 77);
    expect(created.order.finalAmount, 20000);
    expect(lastBody!.containsKey('cash_received'), isFalse);
    expect(lastBody!.containsKey('change_amount'), isFalse);

    mode = 'replay';
    final replayed = await api.createOrder(
      invoiceCode: 'CKB-EMP01-03-12-26-ABC123',
      orderType: CashierOrderType.dinein,
      paymentMethod: CashierPaymentMethod.cash,
      items: const [
        CashierOrderRequestItem(
          productId: 10,
          quantity: 1,
          optionValueIds: [5],
        ),
      ],
    );
    expect(replayed.replayed, isTrue);

    mode = 'reused';
    await expectLater(
      () => api.createOrder(
        invoiceCode: 'CKB-EMP01-03-12-26-ABC123',
        orderType: CashierOrderType.dinein,
        paymentMethod: CashierPaymentMethod.cash,
        items: const [CashierOrderRequestItem(productId: 10, quantity: 2)],
      ),
      throwsA(
        isA<ConflictException>().having(
          (e) => e.code,
          'code',
          'INVOICE_CODE_REUSED',
        ),
      ),
    );
    client.close();
  });

  test('getOrders and getOrder parse paginated history and 409 NO_ACTIVE_SHIFT', () async {
    var mode = 'list';
    final adapter = _MockAdapter((options) {
      if (mode == 'no_shift') {
        return _jsonResponse(409, {
          'success': false,
          'code': 'NO_ACTIVE_SHIFT',
        });
      }
      if (options.uri.path == '/api/cashier/orders') {
        return _jsonResponse(200, {
          'success': true,
          'data': [
            {
              'id': 77,
              'invoice_code': 'CKB-EMP01-03-12-26-ABC123',
              'cashier_shift_id': 5,
              'cashier_name_snapshot': 'Budi',
              'store_name_snapshot': 'Warkop Cak Kebo',
              'status': 'completed',
              'order_type': 'takeaway',
              'payment_method': 'qris',
              'payment_status': 'paid',
              'gross_amount': 18000,
              'discount_amount': 0,
              'final_amount': 18000,
              'items': [],
            },
          ],
          'meta': {
            'current_page': 1,
            'per_page': 15,
            'total': 1,
            'last_page': 1,
            'has_more': false,
          },
        });
      }
      return _jsonResponse(200, {
        'success': true,
        'data': {
          'id': 77,
          'invoice_code': 'CKB-EMP01-03-12-26-ABC123',
          'cashier_shift_id': 5,
          'cashier_name_snapshot': 'Budi',
          'store_name_snapshot': 'Warkop Cak Kebo',
          'status': 'completed',
          'order_type': 'takeaway',
          'payment_method': 'qris',
          'payment_status': 'paid',
          'gross_amount': 18000,
          'discount_amount': 0,
          'final_amount': 18000,
          'items': [],
        },
      });
    });

    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'cashier-token',
      adapter: adapter,
    );
    final api = CashierApi(client);

    final page = await api.getOrders();
    expect(page.data.single.invoiceCode, 'CKB-EMP01-03-12-26-ABC123');
    final detail = await api.getOrder(77);
    expect(detail.finalAmount, 18000);

    mode = 'no_shift';
    await expectLater(
      () => api.getOrders(),
      throwsA(
        isA<ConflictException>().having(
          (e) => e.code,
          'code',
          'NO_ACTIVE_SHIFT',
        ),
      ),
    );
    client.close();
  });
}

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => _handler(options);
}

ResponseBody _jsonResponse(int statusCode, Map<String, Object?> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

