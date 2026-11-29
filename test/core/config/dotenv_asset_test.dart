import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loads the root dotenv asset with the configured development values',
    () async {
      final config = await AppConfig.load();

      expect(config.environment.name, 'development');
      expect(config.apiBaseUrl, 'http://192.168.0.7:8000/api/');
    },
  );
}
