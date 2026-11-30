import 'dart:io';

import 'package:dio/dio.dart';

import '../../errors/api_error_handler.dart';
import '../../errors/app_exception.dart';

typedef ApiLogSink = void Function(Map<String, Object?> event);
typedef UnauthorizedResponseHandler = Future<void> Function();
typedef ServerTimeCallback = void Function(DateTime serverTime);

class ApiInterceptor extends Interceptor {
  static const transientBearerExtraKey = 'internal.transientBearerToken';

  // The callback stays private because it can read the bearer token.
  ApiInterceptor({
    required this._tokenProvider,
    required this._errorHandler,
    this._onUnauthorized,
    this._logSink,
    this._onServerTime,
  });

  final Future<String?> Function() _tokenProvider;
  final ApiErrorHandler _errorHandler;
  final UnauthorizedResponseHandler? _onUnauthorized;
  final ApiLogSink? _logSink;
  final ServerTimeCallback? _onServerTime;
  Future<void>? _unauthorizedHandling;
  bool _unauthorizedHandled = false;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      options.headers.removeWhere(
        (key, value) => key.toLowerCase() == 'authorization',
      );
      final transientToken = options.extra.remove(transientBearerExtraKey);
      if (transientToken is String) {
        options.extra[transientBearerExtraKey] = true;
      }
      final token =
          (transientToken is String ? transientToken : await _tokenProvider())
              ?.trim();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      _log({'event': 'request', 'method': options.method});
      handler.next(options);
    } on AppException catch (error) {
      handler.reject(DioException(requestOptions: options, error: error));
    } on Exception {
      handler.reject(
        DioException(requestOptions: options, error: const StorageException()),
      );
    }
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300 &&
        _isLoginRequest(response.requestOptions)) {
      _unauthorizedHandled = false;
    }
    final dateHeader = response.headers.value('date');
    if (dateHeader != null && _onServerTime != null) {
      try {
        _onServerTime(HttpDate.parse(dateHeader));
      } catch (_) {}
    }
    _log({
      'event': 'response',
      'method': response.requestOptions.method,
      'statusCode': response.statusCode,
    });
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final mapped = mapDioException(err, _errorHandler);
    _log({
      'event': 'error',
      'method': err.requestOptions.method,
      'statusCode': ?err.response?.statusCode,
      'errorType': mapped.runtimeType.toString(),
    });
    final status = err.response?.statusCode;
    if (status == 401 && _shouldExpireSession(err.requestOptions)) {
      await _handleUnauthorizedOnce();
    }
    handler.next(err.copyWith(error: mapped));
  }

  bool _shouldExpireSession(RequestOptions request) {
    if (request.extra[transientBearerExtraKey] == true) return false;
    final hasBearer = request.headers.entries.any(
      (entry) =>
          entry.key.toLowerCase() == 'authorization' &&
          entry.value is String &&
          (entry.value as String).trim().isNotEmpty,
    );
    if (!hasBearer) return false;
    return !_isLoginRequest(request);
  }

  bool _isLoginRequest(RequestOptions request) {
    final path = Uri.tryParse(request.path)?.path ?? request.path;
    final segments = path.split('/').where((part) => part.isNotEmpty);
    return request.method.toUpperCase() == 'POST' &&
        segments.isNotEmpty &&
        segments.last == 'login';
  }

  Future<void> _handleUnauthorizedOnce() async {
    final handler = _onUnauthorized;
    if (handler == null || _unauthorizedHandled) return;
    _unauthorizedHandled = true;
    final active = _unauthorizedHandling;
    if (active != null) return active;
    final handling = handler();
    _unauthorizedHandling = handling;
    try {
      await handling;
    } on Object {
      // Keep the original HTTP 401 observable if local cleanup also fails.
    } finally {
      if (identical(_unauthorizedHandling, handling)) {
        _unauthorizedHandling = null;
      }
    }
  }

  void _log(Map<String, Object?> event) {
    try {
      _logSink?.call(Map.unmodifiable(event));
    } on Exception {
      // Diagnostics must not alter request behavior.
    }
  }
}

AppException mapDioException(DioException error, ApiErrorHandler errorHandler) {
  if (error.error is AppException) return error.error! as AppException;
  if (error.error is FormatException || error.error is TypeError) {
    return const ParsingException();
  }
  if (error.response != null) {
    final statusCode = error.response?.statusCode;
    if (error.type == DioExceptionType.unknown &&
        statusCode != null &&
        statusCode >= 200 &&
        statusCode < 300) {
      return const ParsingException();
    }
    return errorHandler.fromResponse(
      statusCode: statusCode,
      body: error.response?.data,
    );
  }

  return switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => const TimeoutException(),
    DioExceptionType.cancel => const RequestCancelledException(),
    DioExceptionType.connectionError ||
    DioExceptionType.badCertificate => const NetworkException(),
    DioExceptionType.badResponse || DioExceptionType.unknown =>
      errorHandler.fromResponse(statusCode: null, body: null),
  };
}
