import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app_environment.dart';

final class AppConfigException implements Exception {
  const AppConfigException(this.message);

  final String message;

  @override
  String toString() => 'AppConfigException: $message';
}

class AppConfig {
  const AppConfig({
    required this.environment,
    this.apiBaseUrl = '',
    this.apiConnectTimeout = const Duration(seconds: 15),
    this.apiSendTimeout = const Duration(seconds: 30),
    this.apiReceiveTimeout = const Duration(seconds: 30),
  });

  final AppEnvironment environment;
  final String apiBaseUrl;
  final Duration apiConnectTimeout;
  final Duration apiSendTimeout;
  final Duration apiReceiveTimeout;

  bool get isProduction => environment == AppEnvironment.production;

  static Future<AppConfig> load({String fileName = '.env'}) async {
    try {
      await dotenv.load(fileName: fileName);
    } catch (_) {
      throw const AppConfigException('Unable to load the environment asset.');
    }
    return AppConfig.fromLoadedEnvironment();
  }

  factory AppConfig.fromLoadedEnvironment() {
    if (!dotenv.isInitialized) {
      throw const AppConfigException(
        'AppConfig.load() must complete before reading configuration.',
      );
    }

    final values = dotenv.env;
    final environmentValue = _required(values, 'APP_ENV');
    final AppEnvironment environment;
    try {
      environment = AppEnvironment.parse(environmentValue);
    } on FormatException {
      throw const AppConfigException(
        'APP_ENV must be development or production.',
      );
    }

    final apiBaseUrl = _normalizeApiBaseUrl(
      _required(values, 'API_BASE_URL'),
      environment: environment,
    );

    return AppConfig(
      environment: environment,
      apiBaseUrl: apiBaseUrl,
      apiConnectTimeout: _parseTimeout(values, 'API_CONNECT_TIMEOUT_SECONDS'),
      apiSendTimeout: _parseTimeout(values, 'API_SEND_TIMEOUT_SECONDS'),
      apiReceiveTimeout: _parseTimeout(values, 'API_RECEIVE_TIMEOUT_SECONDS'),
    );
  }

  static String _required(Map<String, String> values, String key) {
    final value = values[key]?.trim();
    if (value == null || value.isEmpty) {
      throw AppConfigException('$key is required in .env.');
    }
    return value;
  }

  static String _normalizeApiBaseUrl(
    String value, {
    required AppEnvironment environment,
  }) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const AppConfigException(
        'API_BASE_URL must be an absolute HTTP or HTTPS URL without credentials, query, or fragment.',
      );
    }
    if (environment == AppEnvironment.production && uri.scheme != 'https') {
      throw const AppConfigException(
        'API_BASE_URL must use HTTPS in production.',
      );
    }

    final normalized = uri.toString();
    return normalized.endsWith('/') ? normalized : '$normalized/';
  }

  static Duration _parseTimeout(Map<String, String> values, String key) {
    final value = _required(values, key);
    final seconds = int.tryParse(value);
    if (seconds == null || seconds <= 0) {
      throw AppConfigException('$key must be a positive integer.');
    }
    return Duration(seconds: seconds);
  }
}
