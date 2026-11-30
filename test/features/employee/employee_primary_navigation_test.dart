import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:warkop_ckb_mobile/app/navigation/navigation_item.dart';
import 'package:warkop_ckb_mobile/app/navigation/workspace_route_definition.dart';
import 'package:warkop_ckb_mobile/app/navigation/workspace_shell.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_resolver.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

void main() {
  testWidgets('direct link selects the matching primary PageView page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final routes = _primaryRoutes();
    final router = GoRouter(
      initialLocation: '/employee/profile',
      routes: [
        ShellRoute(
          builder: (context, state, child) => EmployeeStyleShell(
            configuration: _employeeConfiguration(),
            primaryRoutes: routes,
            child: child,
          ),
          routes: [
            for (final route in routes)
              GoRoute(
                path: route.location,
                builder: (context, state) => const SizedBox.shrink(),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Profile page'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('footer tap and horizontal swipe stay in sync with PageView', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final routes = _primaryRoutes();
    final router = GoRouter(
      initialLocation: '/employee/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => EmployeeStyleShell(
            configuration: _employeeConfiguration(),
            primaryRoutes: routes,
            child: child,
          ),
          routes: [
            for (final route in routes)
              GoRoute(
                path: route.location,
                builder: (context, state) =>
                    Text('Route ${route.navigation.label}'),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Home page'), findsOneWidget);
    await tester.tap(find.text('Presensi'));
    await tester.pumpAndSettle();
    expect(find.text('Presensi page'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );

    await tester.drag(
      find.byKey(const ValueKey('employee-primary-page-view')),
      const Offset(-280, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profile page'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(router.routeInformationProvider.value.uri.path, '/employee/profile');

    for (final viewport in [const Size(800, 1024), const Size(1024, 768)]) {
      tester.view.physicalSize = viewport;
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        2,
      );
      expect(find.text('Profile page'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Home page'), findsOneWidget);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      0,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('footer page transition eases through its midpoint', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final routes = _primaryRoutes();
    final router = GoRouter(
      initialLocation: '/employee/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => EmployeeStyleShell(
            configuration: _employeeConfiguration(),
            primaryRoutes: routes,
            child: child,
          ),
          routes: [
            for (final route in routes)
              GoRoute(
                path: route.location,
                builder: (context, state) =>
                    Text('Route ${route.navigation.label}'),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));

    final page = tester
        .widget<PageView>(
          find.byKey(const ValueKey('employee-primary-page-view')),
        )
        .controller!
        .page!;
    expect(page, inInclusiveRange(0.95, 1.1));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/employee/profile');
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule detail route remains outside primary PageView', (
    tester,
  ) async {
    final routes = _primaryRoutes();
    final router = GoRouter(
      initialLocation: '/employee/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => EmployeeStyleShell(
            configuration: _employeeConfiguration(),
            primaryRoutes: routes,
            child: child,
          ),
          routes: [
            for (final route in routes)
              GoRoute(
                path: route.location,
                builder: (context, state) =>
                    Text('Route ${route.navigation.label}'),
              ),
            GoRoute(
              path: '/employee/schedules/:scheduleId',
              builder: (context, state) => const Text('Schedule detail'),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    router.go('/employee/schedules/7');
    await tester.pumpAndSettle();
    expect(find.text('Schedule detail'), findsOneWidget);
    expect(find.text('Home page'), findsNothing);
    expect(
      find.byKey(const ValueKey('employee-primary-page-view')),
      findsNothing,
    );
    expect(
      find.byKey(
        const ValueKey('employee-primary-page-view'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

List<WorkspaceRouteDefinition> _primaryRoutes() => [
  _route('/employee/home', 'Home', 0, 'Home page'),
  _route('/employee/attendance', 'Presensi', 1, 'Presensi page'),
  _route('/employee/profile', 'Profile', 2, 'Profile page'),
];

WorkspaceRouteDefinition _route(
  String path,
  String label,
  int order,
  String page,
) => WorkspaceRouteDefinition(
  name: 'test-${label.toLowerCase()}',
  navigation: NavigationItem(
    location: path,
    label: label,
    icon: FontAwesomeIcons.house,
    order: order,
    workspace: WorkspaceRole.employee,
  ),
  pageBuilder: (_) => Text(page),
);

WorkspaceConfiguration _employeeConfiguration() =>
    (const WorkspaceResolver().resolve(
      AccountRole.fromServerValue('employee'),
    ) as ResolvedWorkspace).configuration;
