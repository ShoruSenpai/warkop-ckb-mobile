import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/navigation/navigation_registry.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_role.dart';

void main() {
  group('workspace navigation registry', () {
    test('provides ordered employee destinations from its own registry', () {
      final items = NavigationRegistry.visibleFor(WorkspaceRole.employee);

      expect(items.map((item) => item.label), ['Home', 'Presensi', 'Profile']);
      expect(items.map((item) => item.order), [0, 1, 2]);
      expect(
        items.every((item) => item.workspace == WorkspaceRole.employee),
        isTrue,
      );
    });

    test('does not mix other workspaces into employee navigation', () {
      final employeeItems = NavigationRegistry.visibleFor(
        WorkspaceRole.employee,
      );
      final cashierItems = NavigationRegistry.visibleFor(WorkspaceRole.cashier);

      expect(employeeItems.any((item) => cashierItems.contains(item)), isFalse);
      expect(cashierItems, isEmpty);
    });

    test('owns separate hidden entry routes for Admin and Owner', () {
      final adminRoutes = NavigationRegistry.routesFor(WorkspaceRole.admin);
      final ownerRoutes = NavigationRegistry.routesFor(WorkspaceRole.owner);

      expect(adminRoutes.map((route) => route.location), ['/admin/home']);
      expect(ownerRoutes.map((route) => route.location), ['/owner/home']);
      expect(adminRoutes.single.useWorkspaceShell, isTrue);
      expect(ownerRoutes.single.useWorkspaceShell, isTrue);
      expect(adminRoutes.single.navigation.isVisible, isFalse);
      expect(ownerRoutes.single.navigation.isVisible, isFalse);
      expect(NavigationRegistry.visibleFor(WorkspaceRole.admin), isEmpty);
      expect(NavigationRegistry.visibleFor(WorkspaceRole.owner), isEmpty);
    });

    test(
      'Cashier registry owns Standby route without operational navigation',
      () {
        final routes = NavigationRegistry.routesFor(WorkspaceRole.cashier);

        expect(routes.map((route) => route.location), ['/cashier/standby']);
        expect(routes.single.name, 'cashier-standby');
        expect(routes.single.useWorkspaceShell, isTrue);
        expect(routes.single.navigation.isVisible, isFalse);
        expect(NavigationRegistry.visibleFor(WorkspaceRole.cashier), isEmpty);
        expect(routes.any((route) => route.location.contains('/pos')), isFalse);
      },
    );

    test(
      'registers Employee detail routes without adding them to navigation',
      () {
        final routes = NavigationRegistry.routesFor(WorkspaceRole.employee);
        final detail = routes.singleWhere(
          (route) => route.location == '/employee/preview-detail',
        );

        expect(routes, hasLength(7));
        expect(
          routes
              .singleWhere(
                (route) => route.location == '/employee/schedules/:scheduleId',
              )
              .navigation
              .isVisible,
          isFalse,
        );
        expect(detail.useWorkspaceShell, isFalse);
        expect(detail.navigation.isVisible, isFalse);
        final checkIn = routes.singleWhere(
          (route) => route.location == '/employee/attendance/check-in',
        );
        expect(checkIn.useWorkspaceShell, isTrue);
        expect(checkIn.navigation.isVisible, isFalse);
        expect(
          NavigationRegistry.visibleFor(WorkspaceRole.employee)
              .map((item) => item.location),
          ['/employee/home', '/employee/attendance', '/employee/profile'],
        );
      },
    );

    test('filters hidden destinations and orders the remaining items', () {
      final items = NavigationRegistry.visibleFrom([
        NavigationRegistry.previewHiddenItem.navigation,
        NavigationRegistry.employeeProfile.navigation,
        NavigationRegistry.employeeHome.navigation,
      ]);

      expect(items.map((item) => item.label), ['Home', 'Profile']);
    });
  });
}
