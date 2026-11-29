import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_service.dart';
import 'package:warkop_ckb_mobile/features/auth/data/api_authentication_repository.dart';
import 'package:warkop_ckb_mobile/features/auth/data/installation_identity.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';

void main() {
  group('ApiAuthenticationRepository.login', () {
    test(
      'posts Laravel credentials and stores token before returning identity',
      () async {
        final storage = _MemorySecureStorage();
        final adapter = _FakeAuthAdapter(
          statusCode: 200,
          body: _successResponse,
        );
        final logEvents = <Map<String, Object?>>[];
        final client = _createClient(storage, adapter, logEvents: logEvents);
        final repository = ApiAuthenticationRepository(
          apiClient: client,
          secureStorage: SecureStorageService(storage),
        );

        final user = await repository.login(_employeeCredentials);

        expect(user.id, '42');
        expect(user.role.serverValue, 'employee');
        expect(
          storage.values[SecureStorageKeys.accessToken],
          'opaque-fake-token',
        );
        expect(adapter.requestMethod, 'POST');
        expect(adapter.requestUri?.path, '/api/login');
        expect(adapter.requestBody, {
          'email': 'employee@example.test',
          'password': 'fake-password-value',
          'device_name': 'mobile',
          'device_id': '9cf8057a-d946-4d89-b5b8-cbe289895dbc',
        });
        final logText = jsonEncode(logEvents);
        expect(logText, isNot(contains('fake-password-value')));
        expect(logText, isNot(contains('opaque-fake-token')));
        client.close();
      },
    );

    test('creates and persists an installation UUID when mobile credentials omit it', () async {
      const installationId = '9cf8057a-d946-4d89-b5b8-cbe289895dbc';
      final storage = _MemorySecureStorage();
      final adapter = _FakeAuthAdapter(statusCode: 200, body: _successResponse);
      final client = _createClient(storage, adapter);
      final repository = ApiAuthenticationRepository(
        apiClient: client,
        secureStorage: SecureStorageService(storage),
        installationIdentity: InstallationIdentity(
          SecureStorageService(storage),
          idGenerator: () => installationId,
        ),
      );

      await repository.login(
        const LoginCredentials(
          email: 'employee@example.test',
          password: 'fake-password-value',
          deviceName: 'mobile',
        ),
      );

      expect(adapter.requestBody?['device_id'], installationId);
      expect(storage.values['installation.id'], installationId);
      client.close();
    });

    for (final role in ['admin', 'owner', 'auditor']) {
      test('rejects $role without persisting its issued token', () async {
        final storage = _MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'previous-local-token';
        storage.values.addAll({
          SecureStorageKeys.localRole: 'employee',
          SecureStorageKeys.localUserId: 'old-employee',
          SecureStorageKeys.employeeSessionStartedAt:
              '2026-11-29T00:00:00.000Z',
        });
        final adapter = _QueuedAuthAdapter([
          _AdapterResponse(200, _responseForRole(role)),
          const _AdapterResponse(200, {
            'success': true,
            'message': 'Logout success.',
          }),
        ]);
        final logEvents = <Map<String, Object?>>[];
        final client = _createClient(storage, adapter, logEvents: logEvents);
        final repository = ApiAuthenticationRepository(
          apiClient: client,
          secureStorage: SecureStorageService(storage),
        );

        await expectLater(
          repository.login(_employeeCredentials),
          throwsA(isA<Exception>()),
        );

        expect(
          storage.values.containsKey(SecureStorageKeys.accessToken),
          isFalse,
        );
        expect(storage.values, isEmpty);
        expect(adapter.requests, hasLength(2));
        expect(adapter.requests[0].uri.path, '/api/login');
        expect(adapter.requests[1].method, 'POST');
        expect(adapter.requests[1].uri.path, '/api/logout');
        expect(
          _header(adapter.requests[1].headers, 'authorization'),
          'Bearer opaque-fake-token',
        );
        expect(jsonEncode(logEvents), isNot(contains('opaque-fake-token')));
        client.close();
      });
    }

    test(
      'does not persist a rejected token when server revocation fails',
      () async {
        final storage = _MemorySecureStorage();
        final adapter = _QueuedAuthAdapter([
          _AdapterResponse(200, _responseForRole('admin')),
          const _AdapterResponse(503, {'error': 'HTTP_ERROR'}),
        ]);
        final client = _createClient(storage, adapter);
        final repository = ApiAuthenticationRepository(
          apiClient: client,
          secureStorage: SecureStorageService(storage),
        );

        await expectLater(
          repository.login(_employeeCredentials),
          throwsA(isA<Exception>()),
        );

        expect(
          storage.values.containsKey(SecureStorageKeys.accessToken),
          isFalse,
        );
        expect(adapter.requests, hasLength(2));
        client.close();
      },
    );

    test(
      'maps Laravel credential rejection and does not store a token',
      () async {
        final storage = _MemorySecureStorage();
        final adapter = _FakeAuthAdapter(
          statusCode: 401,
          body: {'success': false, 'message': 'private server detail'},
        );
        final client = _createClient(storage, adapter);
        final repository = ApiAuthenticationRepository(
          apiClient: client,
          secureStorage: SecureStorageService(storage),
        );

        await expectLater(
          repository.login(_employeeCredentials),
          throwsA(isA<UnauthorizedException>()),
        );
        expect(storage.values, isEmpty);
        client.close();
      },
    );

    test('rejects malformed success data without persisting a token', () async {
      final storage = _MemorySecureStorage();
      final adapter = _FakeAuthAdapter(
        statusCode: 200,
        body: {
          'success': true,
          'data': {'token': 'opaque-fake-token'},
        },
      );
      final client = _createClient(storage, adapter);
      final repository = ApiAuthenticationRepository(
        apiClient: client,
        secureStorage: SecureStorageService(storage),
      );

      await expectLater(
        repository.login(_employeeCredentials),
        throwsA(isA<ParsingException>()),
      );
      expect(storage.values, isEmpty);
      client.close();
    });

    test('does not return identity if secure token storage fails', () async {
      final storage = _MemorySecureStorage()
        ..writeFailure = Exception('secret');
      final adapter = _FakeAuthAdapter(statusCode: 200, body: _successResponse);
      final client = _createClient(storage, adapter);
      final repository = ApiAuthenticationRepository(
        apiClient: client,
        secureStorage: SecureStorageService(storage),
      );

      await expectLater(
        repository.login(_employeeCredentials),
        throwsA(isA<StorageException>()),
      );
      client.close();
    });
  });

  group('ApiAuthenticationRepository.logout', () {
    test(
      'posts with stored Bearer token and deletes only that token on success',
      () async {
        final storage = _MemorySecureStorage()
          ..values.addAll({
            SecureStorageKeys.accessToken: 'opaque-fake-token',
            'unrelated.local.value': 'retain',
          });
        final adapter = _FakeAuthAdapter(
          statusCode: 200,
          body: {'success': true, 'message': 'Logout success.'},
        );
        final client = _createClient(storage, adapter);
        final repository = ApiAuthenticationRepository(
          apiClient: client,
          secureStorage: SecureStorageService(storage),
        );

        await repository.logout();

        expect(adapter.requestMethod, 'POST');
        expect(adapter.requestUri?.path, '/api/logout');
        expect(
          _header(adapter.requestHeaders, 'authorization'),
          'Bearer opaque-fake-token',
        );
        expect(storage.values, {'unrelated.local.value': 'retain'});
        client.close();
      },
    );

    test(
      'retains the local token when server logout cannot be confirmed',
      () async {
        final storage = _MemorySecureStorage()
          ..values[SecureStorageKeys.accessToken] = 'opaque-fake-token';
        final adapter = _FakeAuthAdapter(
          statusCode: 503,
          body: {'error': 'HTTP_ERROR'},
        );
        final client = _createClient(storage, adapter);
        final repository = ApiAuthenticationRepository(
          apiClient: client,
          secureStorage: SecureStorageService(storage),
        );

        await expectLater(repository.logout(), throwsA(isA<ServerException>()));
        expect(
          storage.values[SecureStorageKeys.accessToken],
          'opaque-fake-token',
        );
        client.close();
      },
    );

    test('clears a token Laravel rejects during logout without clearing other keys', () async {
      final storage = _MemorySecureStorage()
        ..values.addAll({
          SecureStorageKeys.accessToken: 'opaque-fake-token',
          'unrelated.local.value': 'retain',
        });
      final adapter = _FakeAuthAdapter(
        statusCode: 401,
        body: {'error': 'UNAUTHENTICATED'},
      );
      final client = _createClient(storage, adapter);
      final repository = ApiAuthenticationRepository(
        apiClient: client,
        secureStorage: SecureStorageService(storage),
      );

      await repository.logout();

      expect(storage.values, {'unrelated.local.value': 'retain'});
      client.close();
    });
  });
}

const _employeeCredentials = LoginCredentials(
  email: 'employee@example.test',
  password: 'fake-password-value',
  deviceName: 'mobile',
  deviceId: '9cf8057a-d946-4d89-b5b8-cbe289895dbc',
);

const _successResponse = <String, Object?>{
  'success': true,
  'message': 'Login success.',
  'data': {
    'token': 'opaque-fake-token',
    'user': {
      'id': 42,
      'username': 'dewi',
      'email': 'employee@example.test',
      'role': 'employee',
      'employee_info': {
        'employee_code': 'EMP-042',
        'full_name': 'Dewi Contoh',
        'position': 'Supervisor',
      },
    },
  },
};

Map<String, Object?> _responseForRole(String role) => {
  'success': true,
  'message': 'Login success.',
  'data': {
    'token': 'opaque-fake-token',
    'user': {
      'id': 42,
      'username': 'account',
      'email': 'account@example.test',
      'role': role,
      'employee_info': null,
    },
  },
};

ApiClient _createClient(
  _MemorySecureStorage storage,
  HttpClientAdapter adapter, {
  List<Map<String, Object?>>? logEvents,
}) => ApiClient(
  config: const AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'http://localhost/api/',
  ),
  tokenProvider: () => storage.read(key: SecureStorageKeys.accessToken),
  adapter: adapter,
  logSink: logEvents?.add,
);

class _FakeAuthAdapter implements HttpClientAdapter {
  _FakeAuthAdapter({required this.statusCode, required this.body});

  final int statusCode;
  final Object body;
  String? requestMethod;
  Uri? requestUri;
  Map<String, dynamic> requestHeaders = {};
  Map<String, Object?>? requestBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestMethod = options.method;
    requestUri = options.uri;
    requestHeaders = Map<String, dynamic>.from(options.headers);
    if (requestStream != null) {
      final bytes = await requestStream.fold<List<int>>(
        <int>[],
        (all, chunk) => all..addAll(chunk),
      );
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map && decoded.keys.every((key) => key is String)) {
        requestBody = Map<String, Object?>.from(decoded);
      }
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _QueuedAuthAdapter implements HttpClientAdapter {
  _QueuedAuthAdapter(this.responses);

  final List<_AdapterResponse> responses;
  final List<_CapturedRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _CapturedRequest(
        method: options.method,
        uri: options.uri,
        headers: Map<String, dynamic>.from(options.headers),
      ),
    );
    final response = responses.removeAt(0);
    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _AdapterResponse {
  const _AdapterResponse(this.statusCode, this.body);

  final int statusCode;
  final Object body;
}

class _CapturedRequest {
  const _CapturedRequest({
    required this.method,
    required this.uri,
    required this.headers,
  });

  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
}

class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};
  Object? writeFailure;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (writeFailure case final failure?) throw failure;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);
}

Object? _header(Map<String, dynamic> headers, String name) => headers.entries
    .where((entry) => entry.key.toLowerCase() == name.toLowerCase())
    .map((entry) => entry.value)
    .firstOrNull;
