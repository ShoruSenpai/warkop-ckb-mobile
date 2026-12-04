import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/storage/local/cache/get_response_cache_repository.dart';
import 'cashier_api.dart';
import 'cashier_models.dart';
import 'cashier_pos_models.dart';

class CashierReadResult<T> {
  const CashierReadResult({
    required this.data,
    required this.source,
    required this.cachedAt,
  });

  final T data;
  final CachedGetSource source;
  final DateTime cachedAt;

  bool get isOffline => source == CachedGetSource.cache;
}

/// Read-only Cashier GET access with account-scoped cache fallback for Standby.
///
/// Write operations (open shift, close shift, terminal logout) live on
/// [CashierApi] and always require an active server connection.
class CashierReadRepository {
  const CashierReadRepository({required this.api, required this.cache});

  final CashierApi api;
  final GetResponseCacheRepository cache;

  Future<CashierReadResult<StoreOperationStatus>> getStoreStatus({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getMap(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/cashier/store-status',
    fetch: () => api.getStoreStatusRaw(cancelToken: cancelToken),
    decode: StoreOperationStatus.fromJson,
  );

  Future<CashierReadResult<CashierShiftState>> getCurrentShift({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getMap(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/cashier/shifts/current',
    fetch: () => api.getCurrentShiftRaw(cancelToken: cancelToken),
    decode: CashierShiftState.fromJson,
  );

  Future<CashierReadResult<List<CashierCategory>>> getCategories({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getList(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/categories',
    fetch: () => api.getCategoriesRaw(cancelToken: cancelToken),
    decode: CashierCategory.fromJson,
  );

  Future<CashierReadResult<List<CashierProduct>>> getProducts({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getList(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/products',
    fetch: () => api.getProductsRaw(cancelToken: cancelToken),
    decode: CashierProduct.fromJson,
  );

  Future<CashierReadResult<List<T>>> _getList<T>({
    required String ownerUserId,
    required String requestKey,
    required Future<List<Map<String, Object?>>> Function() fetch,
    required T Function(Map<String, Object?> json) decode,
  }) async {
    final result = await cache.get(
      ownerUserId: ownerUserId,
      requestKey: requestKey,
      fetch: fetch,
    );
    final payload = result.payload;
    if (payload is List && payload.every((item) => item is Map)) {
      return CashierReadResult(
        data: payload
            .map((item) => decode(Map<String, Object?>.from(item as Map)))
            .toList(growable: false),
        source: result.source,
        cachedAt: result.cachedAt,
      );
    }
    throw const ParsingException(code: 'INVALID_CASHIER_COLLECTION');
  }

  Future<CashierReadResult<T>> _getMap<T>({
    required String ownerUserId,
    required String requestKey,
    required Future<Map<String, Object?>> Function() fetch,
    required T Function(Map<String, Object?> json) decode,
  }) async {
    final result = await cache.get(
      ownerUserId: ownerUserId,
      requestKey: requestKey,
      fetch: fetch,
    );
    final payload = result.payload;
    if (payload is Map && payload.keys.every((k) => k is String)) {
      return CashierReadResult(
        data: decode(Map<String, Object?>.from(payload)),
        source: result.source,
        cachedAt: result.cachedAt,
      );
    }
    throw const ParsingException(code: 'INVALID_CASHIER_RESOURCE');
  }
}
