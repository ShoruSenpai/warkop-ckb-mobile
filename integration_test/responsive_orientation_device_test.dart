import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:warkop_ckb_mobile/app/responsive/device_classification.dart';
import 'package:warkop_ckb_mobile/app/responsive/orientation_manager.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('compact Android display uses portrait orientation policy', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);

    final display = tester.view.display;
    final eligibility = DeviceClassifier.orientationEligibility(
      displaySize: display.size,
      devicePixelRatio: display.devicePixelRatio,
    );
    expect(eligibility, OrientationEligibility.portraitOnly);

    await tester.pumpWidget(
      const MaterialApp(
        home: OrientationManager(child: _CurrentWindowOrientation()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('portrait'), findsOneWidget);
  });
}

class _CurrentWindowOrientation extends StatelessWidget {
  const _CurrentWindowOrientation();

  @override
  Widget build(BuildContext context) {
    return Center(child: Text(MediaQuery.orientationOf(context).name));
  }
}
