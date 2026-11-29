import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_config_provider.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';

const validEnvironment = '''
APP_ENV=development
API_BASE_URL=http://192.168.0.7:8000/api/
API_CONNECT_TIMEOUT_SECONDS=15
API_SEND_TIMEOUT_SECONDS=30
API_RECEIVE_TIMEOUT_SECONDS=30
''';

void main() {
  setUp(dotenv.clean);
  tearDown(dotenv.clean);

  group('AppEnvironment', () {
    test('parses supported values without case sensitivity', () {
      expect(AppEnvironment.parse('development'), AppEnvironment.development);
      expect(AppEnvironment.parse('PRODUCTION'), AppEnvironment.production);
    });

    test('rejects unknown environment names', () {
      expect(() => AppEnvironment.parse('staging'), throwsFormatException);
    });
  });

  test('requires dotenv to be loaded before reading configuration', () {
    expect(AppConfig.fromLoadedEnvironment, throwsA(isA<AppConfigException>()));
  });

  test('reads environment, URL, and all API timeouts from dotenv', () {
    dotenv.loadFromString(envString: validEnvironment);

    final config = AppConfig.fromLoadedEnvironment();

    expect(config.environment, AppEnvironment.development);
    expect(config.apiBaseUrl, 'http://192.168.0.7:8000/api/');
    expect(config.apiConnectTimeout, const Duration(seconds: 15));
    expect(config.apiSendTimeout, const Duration(seconds: 30));
    expect(config.apiReceiveTimeout, const Duration(seconds: 30));
  });

  test('requires APP_ENV, API_BASE_URL, and every timeout value', () {
    dotenv.loadFromString(
      envString: 'APP_ENV=development\nAPI_BASE_URL=http://example.test/api/',
    );

    expect(
      AppConfig.fromLoadedEnvironment,
      throwsA(
        isA<AppConfigException>().having(
          (error) => error.message,
          'message',
          contains('API_CONNECT_TIMEOUT_SECONDS'),
        ),
      ),
    );
  });

  test('requires a non-empty APP_ENV value', () {
    dotenv.loadFromString(
      envString: validEnvironment.replaceFirst('APP_ENV=development\n', ''),
    );

    expect(
      AppConfig.fromLoadedEnvironment,
      throwsA(
        isA<AppConfigException>().having(
          (error) => error.message,
          'message',
          contains('APP_ENV'),
        ),
      ),
    );
  });

  test('rejects an invalid or missing API base URL', () {
    for (final apiBaseUrl in ['not-a-url', '']) {
      dotenv.loadFromString(
        envString: validEnvironment.replaceFirst(
          'http://192.168.0.7:8000/api/',
          apiBaseUrl,
        ),
      );

      expect(
        AppConfig.fromLoadedEnvironment,
        throwsA(isA<AppConfigException>()),
      );
    }
  });

  test('requires HTTPS for production API base URLs', () {
    dotenv.loadFromString(
      envString: validEnvironment.replaceFirst(
        'APP_ENV=development',
        'APP_ENV=production',
      ),
    );

    expect(AppConfig.fromLoadedEnvironment, throwsA(isA<AppConfigException>()));
  });

  test('rejects missing, malformed, and non-positive timeout values', () {
    for (final timeout in ['0', '-1', 'not-a-number']) {
      dotenv.loadFromString(
        envString: validEnvironment.replaceFirst(
          'API_SEND_TIMEOUT_SECONDS=30',
          'API_SEND_TIMEOUT_SECONDS=$timeout',
        ),
      );

      expect(
        AppConfig.fromLoadedEnvironment,
        throwsA(isA<AppConfigException>()),
      );
    }
  });

  test('configuration provider can be overridden for isolated tests', () {
    const testConfig = AppConfig(
      environment: AppEnvironment.production,
      apiBaseUrl: 'https://api.example.test/',
    );
    final container = ProviderContainer(
      overrides: [appConfigProvider.overrideWithValue(testConfig)],
    );
    addTearDown(container.dispose);

    expect(container.read(appConfigProvider), same(testConfig));
    expect(container.read(appConfigProvider).isProduction, isTrue);
  });

  test('configuration provider reads loaded dotenv through AppConfig', () {
    dotenv.loadFromString(envString: validEnvironment);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      container.read(appConfigProvider).apiBaseUrl,
      'http://192.168.0.7:8000/api/',
    );
  });
}
