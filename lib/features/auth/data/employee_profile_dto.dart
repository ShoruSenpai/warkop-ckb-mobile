import '../domain/employee_profile.dart';

final class EmployeeProfileDto {
  const EmployeeProfileDto({
    required this.employeeCode,
    required this.fullName,
    required this.position,
  });

  factory EmployeeProfileDto.fromJson(Map<String, Object?> json) =>
      EmployeeProfileDto(
        employeeCode: _requiredString(json, 'employee_code'),
        fullName: _requiredString(json, 'full_name'),
        position: _requiredString(json, 'position'),
      );

  final String employeeCode;
  final String fullName;
  final String position;

  EmployeeProfile toDomain() => EmployeeProfile(
    employeeCode: employeeCode,
    fullName: fullName,
    position: position,
  );
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException(
      'Employee profile field "$key" is missing or invalid.',
    );
  }
  return value;
}
