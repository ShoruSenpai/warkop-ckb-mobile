import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('connectivity_plus reads Android network interfaces', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);

    final monitor = NetworkConnectivity(
      PluginConnectivitySource(Connectivity()),
    );
    final status = await monitor.checkStatus();

    expect(status.interfaces, isNotEmpty);
  });
}
