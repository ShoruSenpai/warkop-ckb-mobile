import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';

void main() {
  const config = AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'https://api.example.test/api',
  );

  test(
    'reads profile and paginated schedules from Employee resources',
    () async {
      final adapter = _EmployeeAdapter();
      final client = ApiClient(
        config: config,
        tokenProvider: () async => 'employee-token',
        adapter: adapter,
      );
      final api = EmployeeApi(client);

      final profile = await api.getProfile();
      final schedules = await api.getSchedules(
        from: '2026-11-01',
        to: '2026-11-30',
        perPage: 20,
      );

      expect(profile['employee'], {'employee_code': 'EMP-10'});
      expect(schedules.data, [
        {'id': 7, 'shift_name': 'Pagi'},
      ]);
      expect(schedules.meta['current_page'], 1);
      expect(adapter.requests.map((request) => request.uri.path), [
        '/api/employee/profile',
        '/api/employee/schedules',
      ]);
      expect(adapter.requests[1].uri.queryParameters, {
        'from': '2026-11-01',
        'to': '2026-11-30',
        'per_page': '20',
      });
      expect(
        _header(adapter.requests.first.headers, 'authorization'),
        'Bearer employee-token',
      );
      client.close();
    },
  );

  test('supports Employee resource detail and today endpoints', () async {
    final adapter = _EmployeeAdapter();
    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'employee-token',
      adapter: adapter,
    );
    final api = EmployeeApi(client);

    await api.getTodaySchedule();
    await api.getSchedule(7);
    await api.getTodayAttendances();
    await api.getAttendances(from: '2026-11-01', perPage: 5);
    await api.getAttendance(9);

    expect(adapter.requests.map((request) => request.method), [
      'GET',
      'GET',
      'GET',
      'GET',
      'GET',
    ]);
    expect(adapter.requests.map((request) => request.uri.path), [
      '/api/employee/schedules/today',
      '/api/employee/schedules/7',
      '/api/employee/attendances/today',
      '/api/employee/attendances',
      '/api/employee/attendances/9',
    ]);
    expect(adapter.requests[3].uri.queryParameters, {
      'from': '2026-11-01',
      'per_page': '5',
    });
    client.close();
  });

  test('sends final WebP check-in as authenticated multipart with Laravel fields', () async {
    final adapter = _EmployeeAdapter();
    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'employee-token',
      adapter: adapter,
    );
    final api = EmployeeApi(client);
    final image = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}employee-selfie.webp',
    );
    await image.writeAsBytes([
      0x52,
      0x49,
      0x46,
      0x46,
      0x24,
      0,
      0,
      0,
      0x57,
      0x45,
      0x42,
      0x50,
    ]);

    try {
      await api.checkIn(
        selfieImagePath: image.path,
        latitude: -6.2,
        longitude: 106.8,
      );

      final request = adapter.requests.single;
      final body = request.body as String;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/employee/attendances/check-in');
      expect(
        _header(request.headers, 'authorization'),
        'Bearer employee-token',
      );
      expect(request.headers['content-type'], contains('multipart/form-data'));
      expect(body, contains('name="selfie_image"'));
      expect(body, contains('filename="employee-selfie.webp"'));
      expect(body, contains('content-type: image/webp'));
      expect(body, contains('name="latitude"'));
      expect(body, contains('-6.2'));
      expect(body, contains('name="longitude"'));
      expect(body, contains('106.8'));
      expect(body, isNot(contains('name="accuracy"')));
    } finally {
      await image.delete();
      client.close();
    }
  });

  test('sends check-out once without a retry or extra payload', () async {
    final adapter = _EmployeeAdapter();
    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'employee-token',
      adapter: adapter,
    );

    await EmployeeApi(client).checkOut();

    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.method, 'POST');
    expect(
      adapter.requests.single.uri.path,
      '/api/employee/attendances/check-out',
    );
    expect(adapter.requests.single.body, isNull);
    client.close();
  });
}

class _CapturedRequest {
  const _CapturedRequest({
    required this.method,
    required this.uri,
    required this.headers,
    required this.body,
  });

  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final Object? body;
}

class _EmployeeAdapter implements HttpClientAdapter {
  final requests = <_CapturedRequest>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bodyBytes = requestStream == null
        ? null
        : await requestStream.fold<List<int>>(
            <int>[],
            (all, chunk) => all..addAll(chunk),
          );
    requests.add(
      _CapturedRequest(
        method: options.method,
        uri: options.uri,
        headers: Map<String, dynamic>.from(options.headers),
        body: bodyBytes == null
            ? null
            : options.contentType?.startsWith('multipart/form-data') == true
            ? latin1.decode(bodyBytes)
            : utf8.decode(bodyBytes),
      ),
    );

    final response = switch (options.path) {
      '/employee/profile' => {
        'success': true,
        'data': {
          'employee': {'employee_code': 'EMP-10'},
          'account': {'role': 'employee'},
        },
      },
      '/employee/schedules' => {
        'success': true,
        'data': [
          {'id': 7, 'shift_name': 'Pagi'},
        ],
        'links': {'next': null},
        'meta': {'current_page': 1},
      },
      '/employee/attendances/check-in' || '/employee/attendances/check-out' => {
        'success': true,
        'data': {'id': 9},
      },
      '/employee/schedules/7' || '/employee/attendances/9' => {
        'success': true,
        'data': {'id': 7},
      },
      '/employee/schedules/today' ||
      '/employee/attendances/today' => {'success': true, 'data': []},
      _ => {
        'success': true,
        'data': [
          {'id': 9},
        ],
      },
    };

    return ResponseBody.fromString(
      jsonEncode(response),
      options.method == 'POST' ? 201 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Object? _header(Map<String, dynamic> headers, String name) => headers.entries
    .where((entry) => entry.key.toLowerCase() == name.toLowerCase())
    .map((entry) => entry.value)
    .firstOrNull;
