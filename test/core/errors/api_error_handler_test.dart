import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/api_error_handler.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';

void main() {
  const handler = ApiErrorHandler();

  test('maps backend unauthenticated response to UnauthorizedException', () {
    final error = handler.fromResponse(
      statusCode: 401,
      body: const {
        'error': 'UNAUTHENTICATED',
        'message': 'Autentikasi diperlukan. Silakan masuk kembali.',
      },
    );

    expect(error, isA<UnauthorizedException>());
    expect(error.code, 'UNAUTHENTICATED');
    expect(error.userMessage, contains('masuk kembali'));
  });

  test('maps forbidden and active-device conflict separately', () {
    final forbidden = handler.fromResponse(
      statusCode: 403,
      body: const {'success': false, 'message': 'Akses ditolak.'},
    );
    final conflict = handler.fromResponse(
      statusCode: 409,
      body: const {
        'success': false,
        'code': 'ACTIVE_SESSION_EXISTS',
        'message': 'Akun sedang digunakan pada perangkat lain.',
      },
    );

    expect(forbidden, isA<ForbiddenException>());
    expect(conflict, isA<ConflictException>());
    expect(conflict.code, 'ACTIVE_SESSION_EXISTS');
  });

  test('maps validation errors without relying on the response message', () {
    final error = handler.fromResponse(
      statusCode: 422,
      body: const {
        'error': 'VALIDATION_ERROR',
        'message': 'Data yang dikirim tidak valid.',
        'errors': {
          'email': ['Format email tidak valid.'],
          'device_id': ['UUID tidak valid.'],
        },
      },
    );

    expect(error, isA<ValidationException>());
    expect((error as ValidationException).errors, {
      'email': ['Format email tidak valid.'],
      'device_id': ['UUID tidak valid.'],
    });
  });

  test('maps rate limits and server failures to distinct types', () {
    final rateLimit = handler.fromResponse(statusCode: 429, body: null);
    final server = handler.fromResponse(statusCode: 500, body: null);

    expect(rateLimit, isA<RateLimitException>());
    expect(server, isA<ServerException>());
  });

  test('maps missing HTTP status to network failure', () {
    expect(
      handler.fromResponse(statusCode: null, body: null),
      isA<NetworkException>(),
    );
  });

  test('safe diagnostics do not expose response text or credentials', () {
    final error = handler.fromResponse(
      statusCode: 401,
      body: const {
        'error': 'UNAUTHENTICATED',
        'message': 'Bearer secret-token; password=not-for-logs',
      },
    );
    final diagnostic = error.toSafeLogFields().toString();

    expect(diagnostic, contains('UNAUTHENTICATED'));
    expect(diagnostic, isNot(contains('secret-token')));
    expect(diagnostic, isNot(contains('not-for-logs')));
  });

  test('malformed error bodies still map safely', () {
    expect(
      handler.fromResponse(statusCode: 502, body: 'unexpected body'),
      isA<ServerException>(),
    );
    expect(
      handler.fromResponse(statusCode: 400, body: const []),
      isA<ApiException>(),
    );
  });
}
