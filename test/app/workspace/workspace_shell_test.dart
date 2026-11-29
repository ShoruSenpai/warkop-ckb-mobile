import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:warkop_ckb_mobile/app/navigation/workspace_shell.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_resolver.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';

void main() {
  testWidgets('Employee-style shell renders the registry on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpEmployeeShell(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(FaIcon), findsNWidgets(3));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Presensi'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Employee content'), findsOneWidget);
  });

  testWidgets('Employee-style shell uses a rail in a medium window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpEmployeeShell(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Employee-style shell uses a rail in an expanded window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpEmployeeShell(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Employee content state survives responsive navigation changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpEmployeeShell(tester, child: const _CounterContent());
    await tester.tap(find.text('Count 0'));
    await tester.pump();
    expect(find.text('Count 1'), findsOneWidget);

    tester.view.physicalSize = const Size(800, 1024);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Count 1'), findsOneWidget);

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Count 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigation follows window width on a wide physical display', (
    tester,
  ) async {
    tester.view.display.size = const Size(2160, 2400);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.display.resetSize);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpEmployeeShell(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('Employee-style shell shows offline status when requested', (
    tester,
  ) async {
    await _pumpEmployeeShell(tester, isOffline: true);

    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets('Cashier shell has no Employee navigation and shows standby', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CashierShell(
          configuration: _workspace('cashier'),
          child: const Text('Rest / Standby'),
        ),
      ),
    );

    expect(find.text('Rest / Standby'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets(
    'Cashier order entry switches between compact and expanded demo',
    (tester) async {
      tester.view.physicalSize = const Size(393, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: CashierShell(
            configuration: _workspace('cashier'),
            mode: CashierShellMode.orderEntry,
            child: const Text('Menu content DEMO'),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('cashier-compact-pos')), findsOneWidget);
      expect(find.text('Kategori · DEMO'), findsOneWidget);
      expect(find.text('Menu · DEMO'), findsOneWidget);
      expect(find.text('Detail produk · DEMO'), findsOneWidget);
      expect(find.text('Keranjang · DEMO'), findsOneWidget);
      expect(find.text('Checkout belum tersedia'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(tester.takeException(), isNull);

      for (final width in [320.0, 600.0, 839.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cashier-compact-pos')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: '$width dp');
      }

      tester.view.physicalSize = const Size(840, 900);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('cashier-expanded-pos')),
        findsOneWidget,
      );
      expect(find.text('Kategori · DEMO'), findsOneWidget);
      expect(find.text('Menu · DEMO'), findsOneWidget);
      expect(find.text('Detail produk · DEMO'), findsOneWidget);
      expect(find.text('Keranjang · DEMO'), findsOneWidget);
      expect(find.text('Checkout belum tersedia'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(tester.takeException(), isNull);

      for (final width in [1024.0, 1280.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cashier-expanded-pos')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: '$width dp');
      }
    },
  );

  testWidgets(
    'Cashier menu child state survives a compact-to-expanded switch',
    (tester) async {
      tester.view.physicalSize = const Size(393, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: CashierShell(
            configuration: _workspace('cashier'),
            mode: CashierShellMode.orderEntry,
            child: const _CounterContent(),
          ),
        ),
      );
      await tester.tap(find.text('Count 0'));
      await tester.pump();
      expect(find.text('Count 1'), findsOneWidget);

      tester.view.physicalSize = const Size(840, 900);
      await tester.pumpAndSettle();

      expect(find.text('Count 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpEmployeeShell(
  WidgetTester tester, {
  bool isOffline = false,
  Widget child = const Text('Employee content'),
}) async {
  final router = GoRouter(
    initialLocation: '/employee/home',
    routes: [
      GoRoute(
        path: '/employee/home',
        builder: (context, state) => EmployeeStyleShell(
          configuration: _workspace('employee'),
          isOffline: isOffline,
          child: child,
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
}

class _CounterContent extends StatefulWidget {
  const _CounterContent();

  @override
  State<_CounterContent> createState() => _CounterContentState();
}

class _CounterContentState extends State<_CounterContent> {
  var count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => count++),
    child: Text('Count $count'),
  );
}

WorkspaceConfiguration _workspace(String role) {
  final resolution = const WorkspaceResolver().resolve(
    AccountRole.fromServerValue(role),
  );
  return (resolution as ResolvedWorkspace).configuration;
}
