import 'package:dio/dio.dart';

import '../../../core/errors/api_error_handler.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/client/api_client.dart';
import 'cashier_models.dart';
import 'cashier_pos_models.dart';

/// Calls the authenticated Laravel `/api/cashier` endpoints.
class CashierApi {
  const CashierApi(this._client);

  final ApiClient _client;

  Future<Map<String, Object?>> getStoreStatusRaw({
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/cashier/store-status',
      cancelToken: cancelToken,
    );
    return _dataMap(response.data);
  }

  Future<StoreOperationStatus> getStoreStatus({
    CancelToken? cancelToken,
  }) async => StoreOperationStatus.fromJson(
    await getStoreStatusRaw(cancelToken: cancelToken),
  );

  Future<Map<String, Object?>> getCurrentShiftRaw({
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/cashier/shifts/current',
      cancelToken: cancelToken,
    );
    return _dataMap(response.data);
  }

  Future<CashierShiftState> getCurrentShift({CancelToken? cancelToken}) async =>
      CashierShiftState.fromJson(
        await getCurrentShiftRaw(cancelToken: cancelToken),
      );

  Future<CashierShiftState> openShift({
    required String pinCode,
    int? scheduleId,
    int? startingCash,
    CancelToken? cancelToken,
  }) async {
    final body = <String, Object?>{
      'pin_code': pinCode,
      'schedule_id': ?scheduleId,
      'starting_cash': ?startingCash,
    };

    final response = await _client.post<Object?>(
      '/cashier/shifts/open',
      data: body,
      options: Options(
        validateStatus: (status) =>
            status != null &&
            ((status >= 200 && status < 300) || status == 409 || status == 429),
      ),
      cancelToken: cancelToken,
    );

    final statusCode = response.statusCode ?? 500;
    if (statusCode == 409) {
      final envelope = _asMap(response.data);
      if (envelope['code'] == 'AMBIGUOUS_SCHEDULE') {
        final data = _asMap(envelope['data']);
        final rawSchedules = data['schedules'];
        final schedules = rawSchedules is List
            ? rawSchedules
                  .whereType<Map>()
                  .map(
                    (item) => CashierScheduleOption.fromJson(
                      Map<String, Object?>.from(item),
                    ),
                  )
                  .toList(growable: false)
            : const <CashierScheduleOption>[];
        throw CashierAmbiguousScheduleException(schedules: schedules);
      }
      throw const ApiErrorHandler().fromResponse(
        statusCode: statusCode,
        body: response.data,
      );
    }

    if (statusCode == 429) {
      final envelope = _asMap(response.data);
      final retryAfter = envelope['retry_after'] is int
          ? envelope['retry_after'] as int
          : int.tryParse('${envelope['retry_after']}');
      throw CashierRateLimitException(
        code: envelope['code'] is String ? envelope['code'] as String : null,
        retryAfter: retryAfter,
      );
    }

    return CashierShiftState.fromJson(_dataMap(response.data));
  }

  Future<CashierShiftState> closeShift({
    int? endingCash,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.post<Object?>(
      '/cashier/shifts/close',
      data: {'ending_cash': ?endingCash},
      cancelToken: cancelToken,
    );
    return CashierShiftState.fromJson(_dataMap(response.data));
  }

  Future<void> terminalLogout({
    required String email,
    required String password,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.post<Object?>(
      '/cashier/terminal/logout',
      data: {'email': email.trim(), 'password': password},
      options: Options(
        validateStatus: (status) =>
            status != null &&
            ((status >= 200 && status < 300) || status == 429),
      ),
      cancelToken: cancelToken,
    );

    if (response.statusCode == 429) {
      final envelope = _asMap(response.data);
      final retryAfter = envelope['retry_after'] is int
          ? envelope['retry_after'] as int
          : int.tryParse('${envelope['retry_after']}');
      throw CashierRateLimitException(
        code: envelope['code'] is String ? envelope['code'] as String : null,
        retryAfter: retryAfter,
      );
    }
  }

  Future<List<Map<String, Object?>>> getCategoriesRaw({
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/categories',
      cancelToken: cancelToken,
    );
    return _dataList(response.data);
  }

  Future<List<CashierCategory>> getCategories({
    CancelToken? cancelToken,
  }) async => (await getCategoriesRaw(cancelToken: cancelToken))
      .map(CashierCategory.fromJson)
      .toList(growable: false);

  Future<List<Map<String, Object?>>> getProductsRaw({
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/products',
      cancelToken: cancelToken,
    );
    return _dataList(response.data);
  }

  Future<List<CashierProduct>> getProducts({CancelToken? cancelToken}) async =>
      (await getProductsRaw(cancelToken: cancelToken))
          .map(CashierProduct.fromJson)
          .toList(growable: false);

  Future<CashierOrderSubmissionResult> createOrder({
    required String invoiceCode,
    required CashierOrderType orderType,
    required CashierPaymentMethod paymentMethod,
    required List<CashierOrderRequestItem> items,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.post<Object?>(
      '/cashier/orders',
      data: {
        'invoice_code': invoiceCode,
        'order_type': orderType.apiValue,
        'payment_method': paymentMethod.apiValue,
        'items': items.map((item) => item.toJson()).toList(growable: false),
      },
      cancelToken: cancelToken,
    );
    final envelope = _asMap(response.data);
    final orderMap = _asMap(envelope['data']);
    final replayed = envelope['replayed'] == true || response.statusCode == 200;
    return CashierOrderSubmissionResult(
      order: CashierOrder.fromJson(orderMap),
      replayed: replayed,
    );
  }

  Future<CashierOrderPage> getOrders({
    int page = 1,
    int perPage = 15,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/cashier/orders',
      queryParameters: {'page': page, 'per_page': perPage},
      cancelToken: cancelToken,
    );
    return CashierOrderPage.fromJson(_asMap(response.data));
  }

  Future<CashierOrder> getOrder(int orderId, {CancelToken? cancelToken}) async {
    final response = await _client.get<Object?>(
      '/cashier/orders/$orderId',
      cancelToken: cancelToken,
    );
    return CashierOrder.fromJson(_dataMap(response.data));
  }

  Map<String, Object?> _dataMap(Object? value) {
    final envelope = _asMap(value);
    return _asMap(envelope['data']);
  }

  List<Map<String, Object?>> _dataList(Object? value) {
    final envelope = _asMap(value);
    final data = envelope['data'];
    if (data is List && data.every((item) => item is Map)) {
      return data.map(_asMap).toList(growable: false);
    }
    throw const ParsingException(code: 'INVALID_CASHIER_COLLECTION');
  }

  Map<String, Object?> _asMap(Object? value) {
    if (value is Map && value.keys.every((k) => k is String)) {
      return Map<String, Object?>.from(value);
    }
    throw const ParsingException(code: 'INVALID_CASHIER_RESOURCE');
  }
}
