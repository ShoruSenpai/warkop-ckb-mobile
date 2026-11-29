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
class GetResponseCacheRepository {
  GetResponseCacheRepository(AppDatabase database)
    : _dao = GetResponseCacheDao(database);

  final GetResponseCacheDao _dao;

  Future<CachedGetResponse> get({
    required String ownerUserId,
    required String requestKey,
    required Future<Object?> Function() fetch,
    DateTime? fetchedAt,
  }) async {
    final owner = ownerUserId.trim();
    if (owner.isEmpty) {
      throw ArgumentError.value(ownerUserId, 'ownerUserId');
    }
    if (!requestKey.startsWith('GET:') || requestKey.length <= 4) {
      throw ArgumentError.value(requestKey, 'requestKey');
    }

    try {
      final payload = await fetch();
      final timestamp = (fetchedAt ?? DateTime.now()).toUtc();
      await _dao.upsert(
        ownerUserId: owner,
        requestKey: requestKey,
        payload: payload,
        cachedAt: timestamp,
      );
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
