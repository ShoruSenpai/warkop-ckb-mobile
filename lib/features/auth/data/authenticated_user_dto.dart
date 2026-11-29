import '../domain/account_role.dart';
import '../domain/authenticated_user.dart';
import '../domain/employee_profile.dart';
import 'employee_profile_dto.dart';

final class AuthenticatedUserDto {
  const AuthenticatedUserDto({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.employeeProfile,
  });

  factory AuthenticatedUserDto.fromJson(Map<String, Object?> json) {
    final employeeInfo = json['employee_info'];
    if (employeeInfo != null && !_isStringKeyedMap(employeeInfo)) {
      throw const FormatException('Employee profile has an invalid format.');
    }

    final roleValue = _requiredString(json, 'role');
    return AuthenticatedUserDto(
      id: _requiredId(json, 'id'),
      username: _requiredString(json, 'username'),
      email: _requiredString(json, 'email'),
      role: AccountRole.fromServerValue(roleValue),
      employeeProfile: employeeInfo == null
          ? null
          : EmployeeProfileDto.fromJson(
              Map<String, Object?>.from(employeeInfo as Map),
            ).toDomain(),
    );
  }

  final String id;
  final String username;
  final String email;
  final AccountRole role;
  final EmployeeProfile? employeeProfile;

  AuthenticatedUser toDomain() => AuthenticatedUser(
    id: id,
    username: username,
    email: email,
    role: role,
    employeeProfile: employeeProfile,
  );
}

bool _isStringKeyedMap(Object? value) =>
    value is Map && value.keys.every((key) => key is String);

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('User field "$key" is missing or invalid.');
  }
  return value;
}

String _requiredId(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int && value > 0) return value.toString();
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('User field "$key" is missing or invalid.');
}
