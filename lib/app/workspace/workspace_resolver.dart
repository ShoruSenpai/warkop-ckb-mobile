import '../../features/auth/domain/account_role.dart';
import 'role_resolver.dart';
import 'workspace_role.dart';
import 'workspace_type.dart';

const employeeWorkspaceLandingRoute = '/employee/home';
const adminWorkspaceLandingRoute = '/admin/home';
const ownerWorkspaceLandingRoute = '/owner/home';
const cashierStandbyRoute = '/cashier/standby';
const cashierPosRoute = '/cashier/pos';
const cashierPrinterRoute = '/cashier/printer';

enum WorkspaceFeature { home, attendance, profile, cashierStandby }

sealed class WorkspaceResolution {
  const WorkspaceResolution();
}

final class ResolvedWorkspace extends WorkspaceResolution {
  const ResolvedWorkspace(this.configuration);

  final WorkspaceConfiguration configuration;
}

final class UnsupportedWorkspace extends WorkspaceResolution {
  const UnsupportedWorkspace({required this.serverRole});

  final String serverRole;
}

final class InvalidWorkspace extends WorkspaceResolution {
  const InvalidWorkspace();
}

final class WorkspaceConfiguration {
  const WorkspaceConfiguration({
    required this.role,
    required this.type,
    required this.landingRoute,
    required this.routePrefix,
    required this.navigationRole,
    required this.features,
    this.requiredPermissions = const {},
  });

  final AccountRole role;
  final WorkspaceType type;
  final String landingRoute;
  final String routePrefix;
  final WorkspaceRole navigationRole;
  final Set<WorkspaceFeature> features;
  final Set<String> requiredPermissions;

  bool canOpenWithPermissions(Set<String> grantedPermissions) =>
      requiredPermissions.every(grantedPermissions.contains);

  bool isFeatureVisible(
    WorkspaceFeature feature, {
    Set<String> grantedPermissions = const {},
  }) =>
      features.contains(feature) && canOpenWithPermissions(grantedPermissions);
}

class WorkspaceResolver {
  const WorkspaceResolver({this.roleResolver = const RoleResolver()});

  final RoleResolver roleResolver;

  WorkspaceResolution resolveServerRole(String? serverRole) {
    if (serverRole == null || serverRole.trim().isEmpty) {
      return const InvalidWorkspace();
    }
    return resolve(AccountRole.fromServerValue(serverRole));
  }

  WorkspaceResolution resolve(AccountRole? role) {
    if (role == null || role.serverValue.trim().isEmpty) {
      return const InvalidWorkspace();
    }

    final roleResolution = roleResolver.resolveRole(role);
    if (roleResolution case UnsupportedRoleResolution(:final serverRole)) {
      return UnsupportedWorkspace(serverRole: serverRole);
    }
    if (roleResolution is InvalidIdentityResolution) {
      return const InvalidWorkspace();
    }
    final resolved = roleResolution as ResolvedRoleResolution;

    final configuration = switch (role.kind) {
      AccountRoleKind.employee => WorkspaceConfiguration(
        role: role,
        type: WorkspaceType.employeeStyle,
        landingRoute: employeeWorkspaceLandingRoute,
        routePrefix: '/employee/',
        navigationRole: WorkspaceRole.employee,
        features: const {
          WorkspaceFeature.home,
          WorkspaceFeature.attendance,
          WorkspaceFeature.profile,
        },
      ),
      AccountRoleKind.admin => WorkspaceConfiguration(
        role: role,
        type: resolved.workspace,
        landingRoute: adminWorkspaceLandingRoute,
        routePrefix: '/admin/',
        navigationRole: WorkspaceRole.admin,
        features: const {},
      ),
      AccountRoleKind.owner => WorkspaceConfiguration(
        role: role,
        type: resolved.workspace,
        landingRoute: ownerWorkspaceLandingRoute,
        routePrefix: '/owner/',
        navigationRole: WorkspaceRole.owner,
        features: const {},
      ),
      AccountRoleKind.cashier => WorkspaceConfiguration(
        role: role,
        type: resolved.workspace,
        landingRoute: cashierStandbyRoute,
        routePrefix: '/cashier/',
        navigationRole: WorkspaceRole.cashier,
        features: const {WorkspaceFeature.cashierStandby},
      ),
      AccountRoleKind.unsupported => null,
    };
    if (configuration == null) {
      return UnsupportedWorkspace(serverRole: role.serverValue);
    }
    return ResolvedWorkspace(configuration);
  }
}
