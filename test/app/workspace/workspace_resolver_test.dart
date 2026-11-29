import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_resolver.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_type.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';

void main() {
  const resolver = WorkspaceResolver();

  test(
    'resolves Employee to the employee-style shell and known entry features',
    () {
      final resolution = resolver.resolve(
        AccountRole.fromServerValue('employee'),
      );

      expect(resolution, isA<ResolvedWorkspace>());
      final workspace = (resolution as ResolvedWorkspace).configuration;
      expect(workspace.type, WorkspaceType.employeeStyle);
      expect(workspace.landingRoute, '/employee/home');
      expect(workspace.navigationRole, WorkspaceRole.employee);
      expect(workspace.features, {
        WorkspaceFeature.home,
        WorkspaceFeature.attendance,
        WorkspaceFeature.profile,
      });
      expect(workspace.requiredPermissions, isEmpty);
      expect(workspace.isFeatureVisible(WorkspaceFeature.profile), isTrue);
      expect(
        workspace.isFeatureVisible(WorkspaceFeature.cashierStandby),
        isFalse,
      );
    },
  );

  test('does not assign a mobile workspace to Admin or Owner', () {
    for (final role in ['admin', 'owner']) {
      expect(
        resolver.resolve(AccountRole.fromServerValue(role)),
        isA<UnsupportedWorkspace>(),
        reason: role,
      );
    }
  });

  test(
    'resolves Cashier to a separate standby shell without Employee features',
    () {
      final resolution = resolver.resolve(
        AccountRole.fromServerValue('cashier'),
      );

      expect(resolution, isA<ResolvedWorkspace>());
      final workspace = (resolution as ResolvedWorkspace).configuration;
      expect(workspace.type, WorkspaceType.cashier);
      expect(workspace.landingRoute, '/cashier/standby');
      expect(workspace.navigationRole, WorkspaceRole.cashier);
      expect(workspace.features, {WorkspaceFeature.cashierStandby});
    },
  );

  test(
    'rejects unknown, blank, or missing role without a default workspace',
    () {
      expect(
        resolver.resolve(AccountRole.fromServerValue('auditor')),
        isA<UnsupportedWorkspace>(),
      );
      expect(resolver.resolve(null), isA<InvalidWorkspace>());
      expect(resolver.resolveServerRole(' '), isA<InvalidWorkspace>());
      expect(
        () => resolver.resolve(AccountRole.fromServerValue(' ')),
        throwsFormatException,
      );
    },
  );

  test('feature visibility honors configured permission requirements', () {
    final workspace = WorkspaceConfiguration(
      role: AccountRole.fromServerValue('employee'),
      type: WorkspaceType.employeeStyle,
      landingRoute: '/owner/home',
      routePrefix: '/owner/',
      navigationRole: WorkspaceRole.employee,
      features: const {WorkspaceFeature.home},
      requiredPermissions: const {'workspace.view'},
    );

    expect(workspace.isFeatureVisible(WorkspaceFeature.home), isFalse);
    expect(
      workspace.isFeatureVisible(
        WorkspaceFeature.home,
        grantedPermissions: const {'workspace.view'},
      ),
      isTrue,
    );
  });
}
