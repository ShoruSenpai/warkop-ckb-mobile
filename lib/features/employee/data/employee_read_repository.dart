import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/storage/local/cache/get_response_cache_repository.dart';
import 'employee_api.dart';

class EmployeeReadResult<T> {
  const EmployeeReadResult({
    required this.data,
    required this.source,
    required this.cachedAt,
  });

  final T data;
  final CachedGetSource source;
  final DateTime cachedAt;

  bool get isOffline => source == CachedGetSource.cache;
}

/// Read-only Employee API access with an account-scoped cache for GET results.
///
/// Write operations intentionally remain on [EmployeeApi] and never enter
/// this cache repository.
class EmployeeReadRepository {
  const EmployeeReadRepository({required this.api, required this.cache});

  final EmployeeApi api;
  final GetResponseCacheRepository cache;

  Future<EmployeeReadResult<Map<String, Object?>>> getProfile({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getMap(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/employee/profile',
    fetch: () => api.getProfile(cancelToken: cancelToken),
  );

  Future<EmployeeReadResult<List<Map<String, Object?>>>> getTodaySchedule({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getList(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/employee/schedules/today',
    fetch: () => api.getTodaySchedule(cancelToken: cancelToken),
  );

  Future<EmployeeReadResult<EmployeeApiPage>> getSchedules({
    required String ownerUserId,
    String? from,
    String? to,
    int? perPage,
    CancelToken? cancelToken,
  }) {
    final queryParameters = _pageQuery(from: from, to: to, perPage: perPage);
    return _getPage(
      ownerUserId: ownerUserId,
      requestKey: _requestKey('/employee/schedules', queryParameters),
      fetch: () async => _pagePayload(
        await api.getSchedules(
          from: from,
          to: to,
          perPage: perPage,
          cancelToken: cancelToken,
        ),
      ),
    );
  }

  Future<EmployeeReadResult<Map<String, Object?>>> getSchedule({
    required String ownerUserId,
    required int scheduleId,
    CancelToken? cancelToken,
  }) => _getMap(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/employee/schedules/$scheduleId',
    fetch: () => api.getSchedule(scheduleId, cancelToken: cancelToken),
  );

  Future<EmployeeReadResult<List<Map<String, Object?>>>> getTodayAttendances({
    required String ownerUserId,
    CancelToken? cancelToken,
  }) => _getList(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/employee/attendances/today',
    fetch: () => api.getTodayAttendances(cancelToken: cancelToken),
  );

  Future<EmployeeReadResult<EmployeeApiPage>> getAttendances({
    required String ownerUserId,
    String? from,
    String? to,
    int? perPage,
    CancelToken? cancelToken,
  }) {
    final queryParameters = _pageQuery(from: from, to: to, perPage: perPage);
    return _getPage(
      ownerUserId: ownerUserId,
      requestKey: _requestKey('/employee/attendances', queryParameters),
      fetch: () async => _pagePayload(
        await api.getAttendances(
          from: from,
          to: to,
          perPage: perPage,
          cancelToken: cancelToken,
        ),
      ),
    );
  }

  Future<EmployeeReadResult<Map<String, Object?>>> getAttendance({
    required String ownerUserId,
    required int attendanceId,
    CancelToken? cancelToken,
  }) => _getMap(
    ownerUserId: ownerUserId,
    requestKey: 'GET:/employee/attendances/$attendanceId',
    fetch: () => api.getAttendance(attendanceId, cancelToken: cancelToken),
  );

  Future<EmployeeReadResult<Map<String, Object?>>?> getCachedAttendance({
    required String ownerUserId,
    required int attendanceId,
  }) async {
    final result = await cache.getCached(
      ownerUserId: ownerUserId,
      requestKey: 'GET:/employee/attendances/$attendanceId',
    );
    if (result == null) return null;
    return EmployeeReadResult(
      data: _asMap(result.payload),
      source: result.source,
      cachedAt: result.cachedAt,
    );
  }

  Future<EmployeeReadResult<Map<String, Object?>>> _getMap({
    required String ownerUserId,
    required String requestKey,
    required Future<Map<String, Object?>> Function() fetch,
  }) async {
    final result = await cache.get(
      ownerUserId: ownerUserId,
      requestKey: requestKey,
      fetch: fetch,
    );
    return EmployeeReadResult(
      data: _asMap(result.payload),
      source: result.source,
      cachedAt: result.cachedAt,
    );
  }

  Future<EmployeeReadResult<List<Map<String, Object?>>>> _getList({
    required String ownerUserId,
    required String requestKey,
    required Future<List<Map<String, Object?>>> Function() fetch,
  }) async {
    final result = await cache.get(
      ownerUserId: ownerUserId,
      requestKey: requestKey,
      fetch: fetch,
    );
    return EmployeeReadResult(
      data: _asList(result.payload),
      source: result.source,
      cachedAt: result.cachedAt,
    );
  }

  Future<EmployeeReadResult<EmployeeApiPage>> _getPage({
    required String ownerUserId,
    required String requestKey,
    required Future<Map<String, Object?>> Function() fetch,
  }) async {
    final result = await cache.get(
      ownerUserId: ownerUserId,
      requestKey: requestKey,
      fetch: fetch,
    );
    final payload = _asMap(result.payload);
    return EmployeeReadResult(
      data: EmployeeApiPage(
        data: _asList(payload['data']),
        links: _optionalMap(payload['links']),
        meta: _optionalMap(payload['meta']),
      ),
      source: result.source,
      cachedAt: result.cachedAt,
    );
  }

  Map<String, Object?> _pagePayload(EmployeeApiPage page) => {
    'data': page.data,
    'links': page.links,
    'meta': page.meta,
  };

  Map<String, String> _pageQuery({String? from, String? to, int? perPage}) => {
    'from': ?from,
    'to': ?to,
    'per_page': ?perPage?.toString(),
  };

  String _requestKey(String path, Map<String, String> queryParameters) {
    final query = Uri(queryParameters: queryParameters).query;
    return 'GET:$path${query.isEmpty ? '' : '?$query'}';
  }

  Map<String, Object?> _asMap(Object? value) {
    if (value is Map && value.keys.every((key) => key is String)) {
      return Map<String, Object?>.from(value);
    }
    throw const ParsingException(code: 'INVALID_CACHED_EMPLOYEE_RESOURCE');
  }

  List<Map<String, Object?>> _asList(Object? value) {
    if (value is List && value.every((item) => item is Map)) {
      return value.map(_asMap).toList(growable: false);
    }
    throw const ParsingException(code: 'INVALID_CACHED_EMPLOYEE_COLLECTION');
  }

  Map<String, Object?> _optionalMap(Object? value) =>
      value == null ? const {} : _asMap(value);
}
