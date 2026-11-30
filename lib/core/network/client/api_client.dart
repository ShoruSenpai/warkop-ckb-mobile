import 'package:dio/dio.dart';

import '../../config/app_config.dart';
import '../../errors/api_error_handler.dart';
import '../../errors/app_exception.dart';
import '../config/api_config.dart';
import 'api_interceptor.dart';

class ApiClient {
  ApiClient({
    required AppConfig config,
    required Future<String?> Function() tokenProvider,
    ApiErrorHandler errorHandler = const ApiErrorHandler(),
    HttpClientAdapter? adapter,
    ApiLogSink? logSink,
    UnauthorizedResponseHandler? onUnauthorized,
    ServerTimeCallback? onServerTime,
  }) : apiConfig = ApiConfig.fromAppConfig(config),
       _errorHandler = errorHandler {
    dio = Dio(
      BaseOptions(
        baseUrl: apiConfig.baseUrl,
        connectTimeout: apiConfig.connectTimeout,
        sendTimeout: apiConfig.sendTimeout,
        receiveTimeout: apiConfig.receiveTimeout,
        responseType: ResponseType.json,
        contentType: Headers.jsonContentType,
        headers: const {Headers.acceptHeader: Headers.jsonContentType},
      ),
    );
    if (adapter != null) dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      ApiInterceptor(
        tokenProvider: tokenProvider,
        errorHandler: errorHandler,
        onUnauthorized: onUnauthorized,
        logSink: logSink,
        onServerTime: onServerTime,
      ),
    );
  }

  final ApiConfig apiConfig;
  final ApiErrorHandler _errorHandler;
  late final Dio dio;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _request<T>(
    'GET',
    path,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _request<T>(
    'POST',
    path,
    data: data,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  /// Sends a one-off bearer token without persisting it locally.
  /// Used to revoke a token issued to a role the mobile app cannot access.
  Future<Response<T>> postWithTransientBearer<T>(
    String path, {
    required String bearerToken,
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _request<T>(
    'POST',
    path,
    data: data,
    queryParameters: queryParameters,
    options: (options ?? Options()).copyWith(
      extra: {
        ...?options?.extra,
        ApiInterceptor.transientBearerExtraKey: bearerToken,
      },
    ),
    cancelToken: cancelToken,
  );

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _request<T>(
    'PUT',
    path,
    data: data,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _request<T>(
    'PATCH',
    path,
    data: data,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _request<T>(
    'DELETE',
    path,
    data: data,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  Future<Response<T>> postMultipart<T>(
    String path, {
    required FormData data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) => _request<T>(
    'POST',
    path,
    data: data,
    queryParameters: queryParameters,
    options: Options(contentType: Headers.multipartFormDataContentType),
    cancelToken: cancelToken,
  );

  Future<Response<T>> _request<T>(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    _validateRelativePath(path);
    try {
      return await dio.request<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: (options ?? Options()).copyWith(method: method),
        cancelToken: cancelToken,
      );
    } on DioException catch (error) {
      final mapped = error.error is AppException
          ? error.error! as AppException
          : mapDioException(error, _errorHandler);
      throw mapped;
    }
  }

  void _validateRelativePath(String path) {
    final uri = Uri.tryParse(path);
    if (path.startsWith('//') ||
        uri == null ||
        uri.hasScheme ||
        uri.hasAuthority) {
      throw ArgumentError.value(
        path,
        'path',
        'must be relative to API base URL',
      );
    }
  }

  void close({bool force = false}) => dio.close(force: force);
}
