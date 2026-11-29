import '../../features/auth/domain/account_role.dart';
import '../../features/auth/domain/authenticated_user.dart';
import 'workspace_type.dart';

sealed class RoleResolution {
  const RoleResolution();
}

final class ResolvedRoleResolution extends RoleResolution {
  const ResolvedRoleResolution({required this.role, required this.workspace});

  final AccountRole role;
  final WorkspaceType workspace;
}

final class UnsupportedRoleResolution extends RoleResolution {
  const UnsupportedRoleResolution({required this.serverRole});

  final String serverRole;
}

final class InvalidIdentityResolution extends RoleResolution {
  const InvalidIdentityResolution();
}

final class RoleResolver {
  const RoleResolver();

  RoleResolution resolve(AuthenticatedUser? user) {
    if (user == null ||
        user.id.trim().isEmpty ||
        user.username.trim().isEmpty ||
        user.email.trim().isEmpty ||
        user.role.serverValue.trim().isEmpty) {
      return const InvalidIdentityResolution();
    }

    return resolveRole(user.role);
  }

  RoleResolution resolveRole(AccountRole role) {
    return switch (role.kind) {
      AccountRoleKind.employee => ResolvedRoleResolution(
        role: role,
        workspace: WorkspaceType.employeeStyle,
      ),
      AccountRoleKind.cashier => ResolvedRoleResolution(
        role: role,
        workspace: WorkspaceType.cashier,
      ),
      AccountRoleKind.admin ||
      AccountRoleKind.owner ||
      AccountRoleKind.unsupported => UnsupportedRoleResolution(
        serverRole: role.serverValue,
      ),
    };
  }
}
