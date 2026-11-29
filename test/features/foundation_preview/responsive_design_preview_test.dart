import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/navigation/navigation_registry.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_role.dart';
import 'package:warkop_ckb_mobile/features/foundation_preview/presentation/responsive_design_preview_page.dart';

void main() {
  test('responsive preview is a hidden Employee development route', () {
    final route = NavigationRegistry.routesFor(WorkspaceRole.employee)
        .singleWhere((route) => route.name == 'employee-responsive-preview');

    expect(route.location, '/employee/responsive-preview');
    expect(route.developmentOnly, isTrue);
    expect(route.navigation.isVisible, isFalse);
    expect(route.useWorkspaceShell, isTrue);
    expect(
      NavigationRegistry.visibleFor(WorkspaceRole.employee)
          .map((item) => item.label),
      ['Home', 'Presensi', 'Profile'],
    );
  });

  testWidgets('responsive preview shows device data and both cashier layouts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: ResponsiveDesignPreviewPage()),
    );

    expect(find.text('Preview responsive (debug)'), findsOneWidget);
    expect(find.text('Layout compact'), findsOneWidget);
    expect(find.text('Employee-style shell aktif'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-cashier-compact')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('preview-cashier-expanded')),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -1800));
    await tester.pumpAndSettle();
    expect(find.text('Icon Font Awesome'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chart DEMO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('responsive preview adapts classification to a tablet viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: ResponsiveDesignPreviewPage()),
    );

    expect(find.text('Layout expanded'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
