import 'account_role.dart';
import 'employee_profile.dart';

final class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.employeeProfile,
  });

  final String id;
  final String username;
  final String email;
  final AccountRole role;
  final EmployeeProfile? employeeProfile;
}
