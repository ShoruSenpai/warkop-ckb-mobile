import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart' as app_errors;
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';

void main() {
  const config = AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'https://api.example.test/api',
  );

  test('uses configured base URL, JSON headers, and secure token', () async {
    final adapter = FakeDioAdapter();
    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'test-access-token',
      adapter: adapter,
    );

    final response = await client.get<Map<String, Object?>>('/profile');

    expect(response.data, {'ok': true});
    expect(
      adapter.requests.single.uri.toString(),
      'https://api.example.test/api/profile',
    );
    expect(adapter.requests.single.headers['accept'], 'application/json');
    expect(
      adapter.requests.single.headers['authorization'],
      'Bearer test-access-token',
    );
  });

  test('uses the AppConfig base URL and timeout values', () async {
    const runtimeConfig = AppConfig(
      environment: AppEnvironment.development,
      apiBaseUrl: 'http://192.168.0.7:8000/api/',
      apiConnectTimeout: Duration(seconds: 11),
      apiSendTimeout: Duration(seconds: 22),
      apiReceiveTimeout: Duration(seconds: 33),
    );
    final adapter = FakeDioAdapter();
    final client = ApiClient(
      config: runtimeConfig,
      tokenProvider: () async => null,
      adapter: adapter,
    );

    await client.get<Object?>('/employee/profile');

    expect(
      adapter.requests.single.uri.toString(),
      'http://192.168.0.7:8000/api/employee/profile',
    );
    expect(client.dio.options.connectTimeout, const Duration(seconds: 11));
    expect(client.dio.options.sendTimeout, const Duration(seconds: 22));
    expect(client.dio.options.receiveTimeout, const Duration(seconds: 33));
  });

  test(
    'removes a caller-supplied authorization header when no token exists',
    () async {
      final adapter = FakeDioAdapter();
      final client = ApiClient(
        config: config,
        tokenProvider: () async => null,
        adapter: adapter,
      );

      await client.get<Object?>(
        '/public',
        options: Options(headers: {'Authorization': 'Bearer stale-token'}),
      );

      expect(
        adapter.requests.single.headers.keys.any(
          (key) => key.toLowerCase() == 'authorization',
        ),
        false,
      );
    },
  );

  test('rejects an empty base URL before a request can be sent', () {
    expect(
      () => ApiClient(
        config: const AppConfig(environment: AppEnvironment.development),
        tokenProvider: () async => null,
      ),
      throwsArgumentError,
    );
  });

  test(
    'rejects absolute request URLs to prevent bearer token leakage',
    () async {
      final adapter = FakeDioAdapter();
      final client = ApiClient(
        config: config,
        tokenProvider: () async => 'private-token',
        adapter: adapter,
      );

      await expectLater(
        client.get<Object?>('https://outside.example/path'),
        throwsArgumentError,
      );
      expect(adapter.requests, isEmpty);
    },
  );

  test('maps HTTP 401, 403, 422, and 500 to application errors', () async {
    final cases = <(int, Object, Type)>[
      (401, {'error': 'UNAUTHENTICATED'}, app_errors.UnauthorizedException),
      (403, {'error': 'FORBIDDEN'}, app_errors.ForbiddenException),
      (
        422,
        {
          'error': 'VALIDATION_ERROR',
          'errors': {
            'email': ['invalid'],
          },
        },
        app_errors.ValidationException,
      ),
      (500, {'error': 'HTTP_ERROR'}, app_errors.ServerException),
    ];

    for (final (status, body, errorType) in cases) {
      final client = ApiClient(
        config: config,
        tokenProvider: () async => null,
        adapter: FakeDioAdapter(statusCode: status, body: body),
      );
      await expectLater(
        client.get<Object?>('/error'),
        throwsA(
          isA<app_errors.AppException>().having(
            (error) => error.runtimeType,
            'runtimeType',
            errorType,
          ),
        ),
      );
    }
  });

  test(
    'notifies session handler only for protected API 401 responses',
    () async {
      var unauthorizedCalls = 0;
      final protectedClient = ApiClient(
        config: config,
        tokenProvider: () async => 'session-token',
        adapter: FakeDioAdapter(
          statusCode: 401,
          body: {'error': 'UNAUTHENTICATED'},
        ),
        onUnauthorized: () async {
          unauthorizedCalls++;
        },
      );
      await expectLater(
        protectedClient.get<Object?>('/employee/profile'),
        throwsA(isA<app_errors.UnauthorizedException>()),
      );
      expect(unauthorizedCalls, 1);

      final loginClient = ApiClient(
        config: config,
        tokenProvider: () async => null,
        adapter: FakeDioAdapter(
          statusCode: 401,
          body: {'message': 'Invalid credentials.'},
        ),
        onUnauthorized: () async {
          unauthorizedCalls++;
        },
      );
      await expectLater(
        loginClient.post<Object?>('/login', data: const {}),
        throwsA(isA<app_errors.UnauthorizedException>()),
      );
      expect(unauthorizedCalls, 1);
    },
  );

  test('403 and network failures do not notify the session handler', () async {
    var unauthorizedCalls = 0;
    final forbiddenClient = ApiClient(
      config: config,
      tokenProvider: () async => 'session-token',
      adapter: FakeDioAdapter(statusCode: 403, body: {'error': 'FORBIDDEN'}),
      onUnauthorized: () async {
        unauthorizedCalls++;
      },
    );
    await expectLater(
      forbiddenClient.get<Object?>('/employee/profile'),
      throwsA(isA<app_errors.ForbiddenException>()),
    );

    final networkClient = ApiClient(
      config: config,
      tokenProvider: () async => 'session-token',
      adapter: FakeDioAdapter(failure: FakeFailure.connection),
      onUnauthorized: () async {
        unauthorizedCalls++;
      },
    );
    await expectLater(
      networkClient.get<Object?>('/employee/profile'),
      throwsA(isA<app_errors.NetworkException>()),
    );
    expect(unauthorizedCalls, 0);
  });

  test('coalesces simultaneous protected 401 handling', () async {
    final releaseCleanup = Completer<void>();
    final cleanupStarted = Completer<void>();
    var unauthorizedCalls = 0;
    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'session-token',
      adapter: FakeDioAdapter(
        statusCode: 401,
        body: {'error': 'UNAUTHENTICATED'},
      ),
      onUnauthorized: () async {
        unauthorizedCalls++;
        if (!cleanupStarted.isCompleted) cleanupStarted.complete();
        await releaseCleanup.future;
      },
    );

    final first = client.get<Object?>('/employee/profile');
    final second = client.get<Object?>('/employee/schedule');
    await cleanupStarted.future.timeout(const Duration(seconds: 2));
    expect(unauthorizedCalls, 1);
    releaseCleanup.complete();
    await Future.wait([
      expectLater(first, throwsA(isA<app_errors.UnauthorizedException>())),
      expectLater(second, throwsA(isA<app_errors.UnauthorizedException>())),
    ]);
    expect(unauthorizedCalls, 1);
  });

  test(
    'maps timeout and network failures without exposing raw detail',
    () async {
      final timeoutClient = ApiClient(
        config: config,
        tokenProvider: () async => null,
        adapter: FakeDioAdapter(failure: FakeFailure.timeout),
      );
      await expectLater(
        timeoutClient.get<Object?>('/timeout'),
        throwsA(isA<app_errors.TimeoutException>()),
      );

      final networkClient = ApiClient(
        config: config,
        tokenProvider: () async => null,
        adapter: FakeDioAdapter(failure: FakeFailure.connection),
      );
      await expectLater(
        networkClient.get<Object?>('/offline'),
        throwsA(isA<app_errors.NetworkException>()),
      );
    },
  );

  test('maps malformed successful JSON to ParsingException', () async {
    final client = ApiClient(
      config: config,
      tokenProvider: () async => null,
      adapter: FakeDioAdapter(malformedJson: true),
    );

    await expectLater(
      client.get<Object?>('/malformed'),
      throwsA(isA<app_errors.ParsingException>()),
    );
  });

  test('supports PUT, PATCH, and DELETE JSON methods', () async {
    final adapter = FakeDioAdapter();
    final client = ApiClient(
      config: config,
      tokenProvider: () async => null,
      adapter: adapter,
    );

    await client.put<Object?>('/resource/1', data: const {'name': 'updated'});
    await client.patch<Object?>('/resource/1', data: const {'active': true});
    await client.delete<Object?>('/resource/1');

    expect(adapter.requests.map((request) => request.method), [
      'PUT',
      'PATCH',
      'DELETE',
    ]);
  });

  test('supports request cancellation', () async {
    final adapter = FakeDioAdapter(waitForCancellation: true);
    final client = ApiClient(
      config: config,
      tokenProvider: () async => null,
      adapter: adapter,
    );
    final cancelToken = CancelToken();

    final request = client.get<Object?>('/slow', cancelToken: cancelToken);
    await Future<void>.delayed(Duration.zero);
    cancelToken.cancel();

    await expectLater(
      request,
      throwsA(isA<app_errors.RequestCancelledException>()),
    );
  });

  test('builds multipart requests and does not retry a failed POST', () async {
    final adapter = FakeDioAdapter(statusCode: 500);
    final client = ApiClient(
      config: config,
      tokenProvider: () async => null,
      adapter: adapter,
    );
    final form = FormData.fromMap({
      'note': 'check-in',
      'selfie_image': MultipartFile.fromBytes([
        1,
        2,
        3,
      ], filename: 'selfie.jpg'),
    });

    await expectLater(
      client.postMultipart<Object?>('/upload', data: form),
      throwsA(isA<app_errors.ServerException>()),
    );

    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.method, 'POST');
    expect(
      adapter.requests.single.contentType,
      startsWith('multipart/form-data'),
    );
  });

  test('logs sanitized fields only', () async {
    final adapter = FakeDioAdapter(
      statusCode: 422,
      body: {'message': 'private response', 'secret': 'body-secret'},
    );
    final logs = <Map<String, Object?>>[];
    final client = ApiClient(
      config: config,
      tokenProvider: () async => 'token-that-must-not-log',
      adapter: adapter,
      logSink: logs.add,
    );

    await expectLater(
      client.post<Object?>('/login', data: {'password': 'do-not-log'}),
      throwsA(isA<app_errors.ValidationException>()),
    );

    final combined = jsonEncode(logs);
    expect(combined, contains('POST'));
    expect(combined, contains('422'));
    expect(combined, isNot(contains('token-that-must-not-log')));
    expect(combined, isNot(contains('do-not-log')));
    expect(combined, isNot(contains('body-secret')));
    expect(combined, isNot(contains('/login')));
  });
}

enum FakeFailure { timeout, connection }

class FakeDioAdapter implements HttpClientAdapter {
  FakeDioAdapter({
    this.statusCode = 200,
    this.body = const {'ok': true},
    this.failure,
    this.waitForCancellation = false,
    this.malformedJson = false,
  });

  final int statusCode;
  final Object body;
  final FakeFailure? failure;
  final bool waitForCancellation;
  final bool malformedJson;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (waitForCancellation) {
      await cancelFuture;
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.cancel,
      );
    }
    switch (failure) {
      case FakeFailure.timeout:
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        );
      case FakeFailure.connection:
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      case null:
        break;
    }
    return ResponseBody.fromString(
      malformedJson ? '{not-json' : jsonEncode(body),
      statusCode,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
