import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('secure storage persists and deletes a value on Android', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final service = container.read(secureStorageServiceProvider);
    final key = 'integration.secure.${DateTime.now().microsecondsSinceEpoch}';

    try {
      await service.write(key: key, value: 'tecno-device-check');
      expect(await service.read(key: key), 'tecno-device-check');

      await service.delete(key: key);
      expect(await service.read(key: key), isNull);
    } finally {
      await service.delete(key: key);
    }
  });
}
