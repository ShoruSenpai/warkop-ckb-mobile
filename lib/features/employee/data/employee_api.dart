import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/client/api_client.dart';

class EmployeeApiPage {
  const EmployeeApiPage({
    required this.data,
    required this.links,
    required this.meta,
  });

  final List<Map<String, Object?>> data;
  final Map<String, Object?> links;
  final Map<String, Object?> meta;
}

/// Calls the authenticated Laravel `/api/employee` resource routes.
///
/// Mutation methods make one foreground request and never retry automatically.
/// They are not connected to the outbox until Laravel provides idempotency.
class EmployeeApi {
  const EmployeeApi(this._client);

  final ApiClient _client;

  Future<Map<String, Object?>> getProfile({CancelToken? cancelToken}) async {
    final response = await _client.get<Object?>(
      '/employee/profile',
      cancelToken: cancelToken,
    );
    return _resourceMap(response.data);
  }

  Future<List<Map<String, Object?>>> getTodaySchedule({
    CancelToken? cancelToken,
  }) async => _resourceList(
    (await _client.get<Object?>(
      '/employee/schedules/today',
      cancelToken: cancelToken,
    )).data,
  );

  Future<EmployeeApiPage> getSchedules({
    String? from,
    String? to,
    int? perPage,
    CancelToken? cancelToken,
  }) => _getPage(
    '/employee/schedules',
    from: from,
    to: to,
    perPage: perPage,
    cancelToken: cancelToken,
  );

  Future<Map<String, Object?>> getSchedule(
    int scheduleId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/employee/schedules/$scheduleId',
      cancelToken: cancelToken,
    );
    return _resourceMap(response.data);
  }

  Future<List<Map<String, Object?>>> getTodayAttendances({
    CancelToken? cancelToken,
  }) async => _resourceList(
    (await _client.get<Object?>(
      '/employee/attendances/today',
      cancelToken: cancelToken,
    )).data,
  );

  Future<EmployeeApiPage> getAttendances({
    String? from,
    String? to,
    int? perPage,
    CancelToken? cancelToken,
  }) => _getPage(
    '/employee/attendances',
    from: from,
    to: to,
    perPage: perPage,
    cancelToken: cancelToken,
  );

  Future<Map<String, Object?>> getAttendance(
    int attendanceId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Object?>(
      '/employee/attendances/$attendanceId',
      cancelToken: cancelToken,
    );
    return _resourceMap(response.data);
  }

  Future<Map<String, Object?>> checkIn({
    required String selfieImagePath,
    required double latitude,
    required double longitude,
    CancelToken? cancelToken,
  }) async {
    final file = File(selfieImagePath);
    final form = FormData.fromMap({
      'selfie_image': await MultipartFile.fromFile(
        file.path,
        filename: file.uri.pathSegments.last,
        contentType: DioMediaType('image', 'webp'),
      ),
      'latitude': latitude,
      'longitude': longitude,
    });
    final response = await _client.postMultipart<Object?>(
      '/employee/attendances/check-in',
      data: form,
      cancelToken: cancelToken,
    );
    return _resourceMap(response.data);
  }

  Future<Map<String, Object?>> checkOut({CancelToken? cancelToken}) async {
    final response = await _client.post<Object?>(
      '/employee/attendances/check-out',
      cancelToken: cancelToken,
    );
    return _resourceMap(response.data);
  }

  Future<EmployeeApiPage> _getPage(
    String path, {
    String? from,
    String? to,
    int? perPage,
    CancelToken? cancelToken,
  }) async {
    final queryParameters = <String, dynamic>{};
    if (from != null) queryParameters['from'] = from;
    if (to != null) queryParameters['to'] = to;
    if (perPage != null) queryParameters['per_page'] = perPage;
    final response = await _client.get<Object?>(
      path,
      queryParameters: queryParameters,
      cancelToken: cancelToken,
    );
    final envelope = _asMap(response.data);
    return EmployeeApiPage(
      data: _asList(envelope['data']),
      links: _asOptionalMap(envelope['links']),
      meta: _asOptionalMap(envelope['meta']),
    );
  }

  Map<String, Object?> _resourceMap(Object? value) {
    final envelope = _asMap(value);
    return _asMap(envelope['data']);
  }

  List<Map<String, Object?>> _resourceList(Object? value) {
    final envelope = _asMap(value);
    return _asList(envelope['data']);
  }

  Map<String, Object?> _asOptionalMap(Object? value) =>
      value == null ? const {} : _asMap(value);

  Map<String, Object?> _asMap(Object? value) {
    if (value is Map && value.keys.every((key) => key is String)) {
      return Map<String, Object?>.from(value);
    }
    throw const ParsingException(code: 'INVALID_EMPLOYEE_RESOURCE');
  }

  List<Map<String, Object?>> _asList(Object? value) {
    if (value is List && value.every((item) => item is Map)) {
      return value.map(_asMap).toList(growable: false);
    }
    throw const ParsingException(code: 'INVALID_EMPLOYEE_COLLECTION');
  }
}
