import '../../config/app_config.dart';
import '../../config/app_environment.dart';

class ApiConfig {
  const ApiConfig({
    required this.baseUrl,
    required this.connectTimeout,
    required this.sendTimeout,
    required this.receiveTimeout,
  });

  final String baseUrl;
  final Duration connectTimeout;
  final Duration sendTimeout;
  final Duration receiveTimeout;

  factory ApiConfig.fromAppConfig(AppConfig config) {
    final rawUrl = config.apiBaseUrl.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError.value(config.apiBaseUrl, 'API_BASE_URL');
    }
    if (config.environment == AppEnvironment.production &&
        uri.scheme != 'https') {
      throw ArgumentError.value(config.apiBaseUrl, 'API_BASE_URL');
    }

    return ApiConfig(
      baseUrl: uri.toString().endsWith('/')
          ? uri.toString()
          : '${uri.toString()}/',
      connectTimeout: config.apiConnectTimeout,
      sendTimeout: config.apiSendTimeout,
      receiveTimeout: config.apiReceiveTimeout,
    );
  }
}
