import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/app_database.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';

void main() {
  const config = AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'https://api.example.test/api',
  );
  late Directory temporaryDirectory;
  late AppDatabase database;
  late _EmployeeReadAdapter adapter;
  late EmployeeReadRepository repository;
  late ApiClient client;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ckb_employee_reads_',
    );
    database = AppDatabase(
      factory: databaseFactoryFfi,
      pathProvider: () async => temporaryDirectory.path,
    );
    adapter = _EmployeeReadAdapter();
    client = ApiClient(
      config: config,
      tokenProvider: () async => 'test-token',
      adapter: adapter,
    );
    repository = EmployeeReadRepository(
      api: EmployeeApi(client),
      cache: GetResponseCacheRepository(database),
    );
  });

  tearDown(() async {
    client.close(force: true);
    await database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'serves the last successful profile GET when network is unavailable',
    () async {
      final online = await repository.getProfile(ownerUserId: 'user-a');
      adapter.failNetwork = true;
      final offline = await repository.getProfile(ownerUserId: 'user-a');

      expect(online.source, CachedGetSource.network);
      expect(offline.source, CachedGetSource.cache);
      expect(offline.data['employee'], {'employee_code': 'EMP-10'});
      expect(offline.cachedAt, online.cachedAt);
      expect(adapter.requests, hasLength(2));
      expect(
        adapter.requests.every((request) => request.method == 'GET'),
        isTrue,
      );
    },
  );

  test(
    'keeps paged GET data including links and metadata in the cache',
    () async {
      final online = await repository.getSchedules(
        ownerUserId: 'user-a',
        from: '2026-11-01',
        perPage: 10,
      );
      adapter.failNetwork = true;
      final offline = await repository.getSchedules(
        ownerUserId: 'user-a',
        from: '2026-11-01',
        perPage: 10,
      );

      expect(online.data.data, hasLength(1));
      expect(offline.source, CachedGetSource.cache);
      expect(offline.data.links, {'next': null});
      expect(offline.data.meta, {'current_page': 1});
      expect(offline.data.data.single['id'], 7);
    },
  );

  test(
    'caches schedule detail by both account and schedule resource',
    () async {
      final online = await repository.getSchedule(
        ownerUserId: 'user-a',
        scheduleId: 7,
      );
      adapter.failNetwork = true;
      final offline = await repository.getSchedule(
        ownerUserId: 'user-a',
        scheduleId: 7,
      );

      expect(online.data['id'], 7);
      expect(offline.source, CachedGetSource.cache);
      expect(offline.data['shift_name'], 'Pagi');
      await expectLater(
        repository.getSchedule(ownerUserId: 'user-b', scheduleId: 7),
        throwsA(isA<NetworkException>()),
      );
    },
  );

  test(
    'reads cached attendance detail before fetching its latest resource',
    () async {
      adapter.attendanceDetail = {
        'id': 21,
        'attendance_date': '2026-11-30',
        'selfie_image_url': 'https://r2.example.test/old.webp',
        'employee': {'employee_code': 'EMP-10', 'full_name': 'Demo Karyawan'},
      };
      await repository.getAttendance(ownerUserId: 'user-a', attendanceId: 21);

      adapter.attendanceDetail = {
        ...adapter.attendanceDetail,
        'selfie_image_url': 'https://r2.example.test/new.webp',
      };
      final cached = await repository.getCachedAttendance(
        ownerUserId: 'user-a',
        attendanceId: 21,
      );

      expect(cached?.source, CachedGetSource.cache);
      expect(
        cached?.data['selfie_image_url'],
        'https://r2.example.test/old.webp',
      );
      expect(adapter.requests, hasLength(1));

      final synced = await repository.getAttendance(
        ownerUserId: 'user-a',
        attendanceId: 21,
      );
      expect(synced.source, CachedGetSource.network);
      expect(
        synced.data['selfie_image_url'],
        'https://r2.example.test/new.webp',
      );
      expect(adapter.requests, hasLength(2));
    },
  );

  test(
    'does not return cached Employee data after Laravel rejects authorization',
    () async {
      await repository.getProfile(ownerUserId: 'user-a');
      adapter.statusCode = 401;

      await expectLater(
        repository.getProfile(ownerUserId: 'user-a'),
        throwsA(isA<UnauthorizedException>()),
      );
    },
  );

  test('keeps cached Employee responses isolated by server user ID', () async {
    await repository.getProfile(ownerUserId: 'user-a');
    adapter.failNetwork = true;

    await expectLater(
      repository.getProfile(ownerUserId: 'user-b'),
      throwsA(isA<NetworkException>()),
    );
  });
}

class _ReadRequest {
  const _ReadRequest(this.method, this.path, this.queryParameters);

  final String method;
  final String path;
  final Map<String, dynamic> queryParameters;
}

class _EmployeeReadAdapter implements HttpClientAdapter {
  final requests = <_ReadRequest>[];
  bool failNetwork = false;
  int statusCode = 200;
  Map<String, Object?> attendanceDetail = {
    'id': 21,
    'attendance_date': '2026-11-30',
    'selfie_image_url': 'https://r2.example.test/attendance.webp',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _ReadRequest(
        options.method,
        options.path,
        Map<String, dynamic>.from(options.queryParameters),
      ),
    );
    if (failNetwork) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline test transport',
      );
    }
    final payload = switch (options.path) {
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
      '/employee/schedules/7' => {
        'success': true,
        'data': {
          'id': 7,
          'shift_name': 'Pagi',
          'schedule_date': '2026-11-30',
          'start_time': '08:00:00',
          'end_time': '16:00:00',
        },
      },
      '/employee/attendances/21' => {'success': true, 'data': attendanceDetail},
      _ => {'success': true, 'data': []},
    };
    return ResponseBody.fromString(
      jsonEncode(payload),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
