final class EmployeeProfileViewData {
  const EmployeeProfileViewData({
    this.employeeCode,
    this.fullName,
    this.position,
    this.phoneNumber,
    this.username,
    this.email,
    this.accountRole,
  });

  factory EmployeeProfileViewData.fromResource(Map<String, Object?> resource) {
    final employee = _nestedMap(resource['employee']);
    final account = _nestedMap(resource['account']);
    return EmployeeProfileViewData(
      employeeCode: _stringValue(employee['employee_code']),
      fullName: _stringValue(employee['full_name']),
      position: _stringValue(employee['position']),
      phoneNumber: _stringValue(employee['phone_number']),
      username: _stringValue(account['username']),
      email: _stringValue(account['email']),
      accountRole: _stringValue(account['role']),
    );
  }

  final String? employeeCode;
  final String? fullName;
  final String? position;
  final String? phoneNumber;
  final String? username;
  final String? email;
  final String? accountRole;
}

Map<String, Object?> _nestedMap(Object? value) {
  if (value is Map && value.keys.every((key) => key is String)) {
    return Map<String, Object?>.from(value);
  }
  return const {};
}

String? _stringValue(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  return value.trim();
}
