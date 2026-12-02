import '../../../errors/app_exception.dart';
import '../database/app_database.dart';
import 'get_response_cache_dao.dart';

enum CachedGetSource { network, cache }

class CachedGetResponse {
  const CachedGetResponse({
    required this.payload,
    required this.source,
    required this.cachedAt,
  });

  final Object? payload;
  final CachedGetSource source;
  final DateTime cachedAt;
}

/// Caches successful JSON responses from GET requests, scoped to a server user.
///
/// Callers must provide a GET-only fetch callback and a stable key beginning
/// with `GET:` that includes the path and any query parameters.
///
/// Concurrent requests for the same `(ownerUserId, requestKey)` are
/// deduplicated, and a monotonic sequence prevents older responses from
/// overwriting newer cache entries.
class GetResponseCacheRepository {
  GetResponseCacheRepository(AppDatabase database)
    : _dao = GetResponseCacheDao(database);

  final GetResponseCacheDao _dao;
  final Map<String, Future<CachedGetResponse>> _inFlight = {};
  final Map<String, int> _requestSequence = {};

  Future<CachedGetResponse?> getCached({
    required String ownerUserId,
    required String requestKey,
  }) async {
    final owner = ownerUserId.trim();
    if (owner.isEmpty) {
      throw ArgumentError.value(ownerUserId, 'ownerUserId');
    }
    if (!requestKey.startsWith('GET:') || requestKey.length <= 4) {
      throw ArgumentError.value(requestKey, 'requestKey');
    }

    final entry = await _dao.get(ownerUserId: owner, requestKey: requestKey);
    if (entry == null) return null;
    return CachedGetResponse(
      payload: entry.payload,
      source: CachedGetSource.cache,
      cachedAt: entry.cachedAt,
    );
  }

  Future<CachedGetResponse> get({
    required String ownerUserId,
    required String requestKey,
    required Future<Object?> Function() fetch,
    DateTime? fetchedAt,
  }) {
    final owner = ownerUserId.trim();
    if (owner.isEmpty) {
      throw ArgumentError.value(ownerUserId, 'ownerUserId');
    }
    if (!requestKey.startsWith('GET:') || requestKey.length <= 4) {
      throw ArgumentError.value(requestKey, 'requestKey');
    }

    final flightKey = '$owner\n$requestKey';
    final existing = _inFlight[flightKey];
    if (existing != null) return existing;

    final sequence = (_requestSequence[flightKey] ?? 0) + 1;
    _requestSequence[flightKey] = sequence;

    final future = _executeGet(
      owner: owner,
      requestKey: requestKey,
      flightKey: flightKey,
      sequence: sequence,
      fetch: fetch,
      fetchedAt: fetchedAt,
    );
    _inFlight[flightKey] = future;
    // Use `ignore()` on the whenComplete future so that any error from [future]
    // is not re-broadcast as an unhandled error through the cleanup chain.
    future.whenComplete(() {
      if (identical(_inFlight[flightKey], future)) {
        _inFlight.remove(flightKey);
      }
    }).ignore();
    return future;
  }

  Future<CachedGetResponse> _executeGet({
    required String owner,
    required String requestKey,
    required String flightKey,
    required int sequence,
    required Future<Object?> Function() fetch,
    DateTime? fetchedAt,
  }) async {
    try {
      final payload = await fetch();
      final timestamp = (fetchedAt ?? DateTime.now()).toUtc();
      if (_requestSequence[flightKey] == sequence) {
        await _dao.upsert(
          ownerUserId: owner,
          requestKey: requestKey,
          payload: payload,
          cachedAt: timestamp,
        );
      }
      return CachedGetResponse(
        payload: payload,
        source: CachedGetSource.network,
        cachedAt: timestamp,
      );
    } on NetworkException catch (error) {
      return _readCached(owner, requestKey, error);
    } on TimeoutException catch (error) {
      return _readCached(owner, requestKey, error);
    }
  }

  Future<CachedGetResponse> _readCached(
    String owner,
    String requestKey,
    AppException originalError,
  ) async {
    final entry = await _dao.get(ownerUserId: owner, requestKey: requestKey);
    if (entry == null) throw originalError;
    return CachedGetResponse(
      payload: entry.payload,
      source: CachedGetSource.cache,
      cachedAt: entry.cachedAt,
    );
  }
}
