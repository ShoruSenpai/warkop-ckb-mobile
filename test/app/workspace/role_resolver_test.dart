import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/workspace/role_resolver.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_type.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/employee_profile.dart';

void main() {
  const resolver = RoleResolver();

  group('RoleResolver workspace mapping', () {
    test('maps Employee to the Employee-style workspace', () {
      final result = resolver.resolve(_user('employee'));

      expect(result, isA<ResolvedRoleResolution>());
      expect(
        (result as ResolvedRoleResolution).workspace,
        WorkspaceType.employeeStyle,
      );
    });

    test('denies Admin and Owner mobile workspace access', () {
      for (final role in ['admin', 'owner']) {
        final result = resolver.resolve(_user(role));

        expect(result, isA<UnsupportedRoleResolution>(), reason: role);
      }
    });

    test('maps Cashier to the separate Cashier workspace', () {
      final result = resolver.resolve(_user('cashier'));

      expect(result, isA<ResolvedRoleResolution>());
      expect(
        (result as ResolvedRoleResolution).workspace,
        WorkspaceType.cashier,
      );
    });

    test('preserves an unknown role and does not assign a workspace', () {
      final result = resolver.resolve(_user('auditor'));

      expect(result, isA<UnsupportedRoleResolution>());
      expect((result as UnsupportedRoleResolution).serverRole, 'auditor');
    });

    test('does not infer role from Employee position', () {
      final user = _user(
        'employee',
        employeeProfile: const EmployeeProfile(
          employeeCode: 'EMP-01',
          fullName: 'Contoh',
          position: 'Owner',
        ),
      );

      final result = resolver.resolve(user);

      expect(result, isA<ResolvedRoleResolution>());
      expect(
        (result as ResolvedRoleResolution).workspace,
        WorkspaceType.employeeStyle,
      );
    });
  });

  group('RoleResolver identity validation', () {
    test('rejects a missing user identity', () {
      expect(resolver.resolve(null), isA<InvalidIdentityResolution>());
    });

    test('rejects incomplete user identity', () {
      expect(
        resolver.resolve(_user('employee', id: ' ')),
        isA<InvalidIdentityResolution>(),
      );
      expect(
        resolver.resolve(_user('employee', username: ' ')),
        isA<InvalidIdentityResolution>(),
      );
      expect(
        resolver.resolve(_user('employee', email: ' ')),
        isA<InvalidIdentityResolution>(),
      );
    });

    test('rejects a blank server role before role resolution', () {
      expect(() => AccountRole.fromServerValue('  '), throwsFormatException);
    });
  });
}

AuthenticatedUser _user(
  String role, {
  String id = '42',
  String username = 'test-user',
  String email = 'user@example.test',
  EmployeeProfile? employeeProfile,
}) => AuthenticatedUser(
  id: id,
  username: username,
  email: email,
  role: AccountRole.fromServerValue(role),
  employeeProfile: employeeProfile,
);
