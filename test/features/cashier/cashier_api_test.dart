import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_api.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_models.dart';

void main() {
  const config = AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'https://api.example.test/api',
  );

  test('reads store status and current shift from Laravel contracts', () async {
    final adapter = _CashierAdapter((options) {
      if (options.uri.path == '/api/cashier/store-status') {
        return _jsonResponse(200, {
          'success': true,
          'data': {
            'is_open': true,
            'operational_status': 'open',
            'operation_mode': 'automatic',
            'reason': null,
            'force_closed_until': null,
            'open_time': '08:00:00',
            'close_time': '23:00:00',
            'evaluated_at': '2026-12-03T08:00:00+07:00',
          },
        });
      }
      if (options.uri.path == '/api/cashier/shifts/current') {
        return _jsonResponse(200, {
          'success': true,
          'data': {'status': 'standby', 'shift': null},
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

    final store = await api.getStoreStatus();
    final shift = await api.getCurrentShift();

    expect(store.isOpen, isTrue);
    expect(store.operationalStatus, 'open');
    expect(shift.isActive, isFalse);
    expect(shift.status, 'standby');
    client.close();
  });

  test('maps ambiguous schedule and rate limit on openShift', () async {
    var mode = 'ambiguous';
    final adapter = _CashierAdapter((options) {
      if (mode == 'ambiguous') {
        return _jsonResponse(409, {
          'success': false,
          'code': 'AMBIGUOUS_SCHEDULE',
          'data': {
            'schedules': [
              {
                'id': 11,
                'shift_name': 'Shift Pagi',
                'schedule_date': '2026-12-03',
                'start_time': '08:00:00',
                'end_time': '15:00:00',
              },
              {
                'id': 12,
                'shift_name': 'Shift Sore',
                'schedule_date': '2026-12-03',
                'start_time': '15:00:00',
                'end_time': '23:00:00',
              },
            ],
          },
        });
      }
      return _jsonResponse(429, {
        'success': false,
        'code': 'TOO_MANY_PIN_ATTEMPTS',
        'retry_after': 45,
      });
    });

    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'cashier-token',
      adapter: adapter,
    );
    final api = CashierApi(client);

    await expectLater(
      () => api.openShift(pinCode: '123456'),
      throwsA(
        isA<CashierAmbiguousScheduleException>().having(
          (e) => e.schedules.length,
          'schedules',
          2,
        ),
      ),
    );

    mode = 'rate_limit';
    await expectLater(
      () => api.openShift(pinCode: '123456'),
      throwsA(
        isA<CashierRateLimitException>().having(
          (e) => e.retryAfter,
          'retryAfter',
          45,
        ),
      ),
    );
    client.close();
  });

  test('maps 401/403 and network errors on terminalLogout', () async {
    var status = 422;
    final adapter = _CashierAdapter((options) {
      if (status == 0) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'offline',
        );
      }
      return _jsonResponse(status, {
        'success': false,
        'code': status == 422
            ? 'INVALID_SUPERVISOR_CREDENTIALS'
            : status == 409
            ? 'ACTIVE_SHIFT_EXISTS'
            : null,
      });
    });

    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'cashier-token',
      adapter: adapter,
    );
    final api = CashierApi(client);

    await expectLater(
      () => api.terminalLogout(email: 'a@b.com', password: 'bad'),
      throwsA(
        isA<ValidationException>().having(
          (e) => e.code,
          'code',
          'INVALID_SUPERVISOR_CREDENTIALS',
        ),
      ),
    );

    status = 409;
    await expectLater(
      () => api.terminalLogout(email: 'a@b.com', password: 'ok'),
      throwsA(
        isA<ConflictException>().having(
          (e) => e.code,
          'code',
          'ACTIVE_SHIFT_EXISTS',
        ),
      ),
    );

    status = 401;
    await expectLater(
      () => api.terminalLogout(email: 'a@b.com', password: 'ok'),
      throwsA(isA<UnauthorizedException>()),
    );

    status = 403;
    await expectLater(
      () => api.terminalLogout(email: 'a@b.com', password: 'ok'),
      throwsA(isA<ForbiddenException>()),
    );

    status = 0;
    await expectLater(
      () => api.terminalLogout(email: 'a@b.com', password: 'ok'),
      throwsA(isA<NetworkException>()),
    );

    client.close();
  });
}

class _CashierAdapter implements HttpClientAdapter {
  _CashierAdapter(this._handler);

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
