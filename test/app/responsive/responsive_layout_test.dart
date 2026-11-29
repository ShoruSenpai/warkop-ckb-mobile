import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/responsive/adaptive_layout.dart';
import 'package:warkop_ckb_mobile/app/responsive/adaptive_navigation_placement.dart';
import 'package:warkop_ckb_mobile/app/responsive/adaptive_panel.dart';
import 'package:warkop_ckb_mobile/app/responsive/device_classification.dart';
import 'package:warkop_ckb_mobile/app/responsive/responsive_builder.dart';
import 'package:warkop_ckb_mobile/app/responsive/responsive_container.dart';
import 'package:warkop_ckb_mobile/app/responsive/responsive_grid.dart';
import 'package:warkop_ckb_mobile/app/responsive/responsive_spacing.dart';

void main() {
  testWidgets('responsive builder classifies all supported viewport widths', (
    tester,
  ) async {
    const cases = <(double, WindowClass)>[
      (320, WindowClass.compact),
      (360, WindowClass.compact),
      (393, WindowClass.compact),
      (480, WindowClass.compact),
      (600, WindowClass.medium),
      (800, WindowClass.medium),
      (839, WindowClass.medium),
      (840, WindowClass.expanded),
      (1024, WindowClass.expanded),
      (1280, WindowClass.expanded),
    ];

    for (final (width, windowClass) in cases) {
      await _setViewport(tester, width);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveBuilder(
              builder: (context, actualClass) => Text(actualClass.name),
            ),
          ),
        ),
      );

      expect(find.text(windowClass.name), findsOneWidget, reason: '$width dp');
      expect(tester.takeException(), isNull, reason: '$width dp');
    }
  });

  testWidgets('responsive container adjusts gutters by window class', (
    tester,
  ) async {
    for (final (width, expectedGutter) in <(double, double)>[
      (480, 16),
      (600, 24),
      (1024, 32),
    ]) {
      await _setViewport(tester, width);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ResponsiveContainer(child: SizedBox.expand())),
        ),
      );

      final containerPadding = tester
          .widgetList<Padding>(find.byType(Padding))
          .first;
      expect(containerPadding.padding, EdgeInsets.all(expectedGutter));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'adaptive layout stacks compact content and splits wider content',
    (tester) async {
      for (final (width, expectedParent) in <(double, Type)>[
        (393, Column),
        (800, Row),
        (1024, Row),
      ]) {
        await _setViewport(tester, width);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AdaptiveLayout(
                primary: const Text('Primary', key: ValueKey('primary')),
                sidePanel: const Text(
                  'Side panel',
                  key: ValueKey('side-panel'),
                ),
              ),
            ),
          ),
        );

        expect(
          find.ancestor(
            of: find.byKey(const ValueKey('primary')),
            matching: find.byType(expectedParent),
          ),
          findsWidgets,
          reason: '$width dp',
        );
        expect(find.byKey(const ValueKey('side-panel')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$width dp');
      }
    },
  );

  testWidgets('adaptive panel fills compact and caps wider layouts', (
    tester,
  ) async {
    for (final (width, expectedPanelWidth) in <(double, double)>[
      (480, 480),
      (800, 320),
      (1024, 360),
    ]) {
      await _setViewport(tester, width);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.centerRight,
              child: AdaptivePanel(
                child: SizedBox.expand(
                  key: const ValueKey('panel-content'),
                  child: const ColoredBox(color: Colors.blue),
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(const ValueKey('panel-content'))).width,
        expectedPanelWidth,
        reason: '$width dp',
      );
      expect(tester.takeException(), isNull, reason: '$width dp');
    }
  });

  testWidgets('responsive grid changes columns at the shared breakpoints', (
    tester,
  ) async {
    for (final (width, expectedColumns) in <(double, int)>[
      (320, 2),
      (480, 2),
      (600, 3),
      (839, 3),
      (840, 4),
      (1280, 4),
    ]) {
      await _setViewport(tester, width);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              child: ResponsiveGrid(
                itemCount: 8,
                itemBuilder: (context, index) =>
                    ColoredBox(color: Colors.blue, child: Text('$index')),
              ),
            ),
          ),
        ),
      );

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, expectedColumns, reason: '$width dp');
      expect(tester.takeException(), isNull, reason: '$width dp');
    }
  });

  testWidgets('responsive spacing selects the matching design token', (
    tester,
  ) async {
    for (final (width, expectedGap) in <(double, double)>[
      (393, 12),
      (800, 16),
      (1024, 24),
    ]) {
      await _setViewport(tester, width);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const SizedBox(key: ValueKey('before'), height: 10),
                const ResponsiveSpacing(key: ValueKey('responsive-gap')),
                const SizedBox(key: ValueKey('after'), height: 10),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(const ValueKey('responsive-gap'))).height,
        expectedGap,
        reason: '$width dp',
      );
    }
  });

  test('navigation placement keeps all primary destinations reachable', () {
    expect(
      AdaptiveNavigationPlacement.forWindowClass(WindowClass.compact),
      AdaptiveNavigationType.bottomBar,
    );
    expect(
      AdaptiveNavigationPlacement.forWindowClass(WindowClass.medium),
      AdaptiveNavigationType.navigationRail,
    );
    expect(
      AdaptiveNavigationPlacement.forWindowClass(WindowClass.expanded),
      AdaptiveNavigationType.navigationRail,
    );
  });
}

Future<void> _setViewport(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
