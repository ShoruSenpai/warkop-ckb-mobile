import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/features/foundation_preview/presentation/foundation_preview_page.dart';

void main() {
  testWidgets('foundation preview renders a labelled demo chart', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: FoundationPreviewPage(showComponentPreview: true),
        ),
      ),
    );

    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('DEMO'), findsOneWidget);
  });
}
