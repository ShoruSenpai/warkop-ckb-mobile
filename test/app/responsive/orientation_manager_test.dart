import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/responsive/orientation_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('updates the orientation request when display size changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.display.size = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.display.resetSize);

    final orientationRequests = <List<Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientationRequests.add(List<Object?>.from(call.arguments as List));
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(home: OrientationManager(child: SizedBox.expand())),
    );
    await tester.pump();

    expect(orientationRequests, hasLength(1));
    expect(orientationRequests.single, ['DeviceOrientation.portraitUp']);

    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.display.size = const Size(1800, 2400);
    await tester.pump();
    await tester.pump();

    expect(orientationRequests, hasLength(2));
    expect(orientationRequests.last, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
