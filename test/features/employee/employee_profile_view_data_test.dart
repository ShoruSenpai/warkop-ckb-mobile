import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/features/employee/profile/data/employee_profile_view_data.dart';

void main() {
  test('keeps employee profile and account identity in separate groups', () {
    final profile = EmployeeProfileViewData.fromResource({
      'employee': {
        'employee_code': 'EMP-10',
        'full_name': 'Priscilla',
        'position': 'Barista',
        'phone_number': '08123456789',
        'is_active': true,
      },
      'account': {
        'username': 'pricil',
        'email': 'pricil@example.test',
        'role': 'employee',
      },
    });

    expect(profile.employeeCode, 'EMP-10');
    expect(profile.fullName, 'Priscilla');
    expect(profile.position, 'Barista');
    expect(profile.phoneNumber, '08123456789');
    expect(profile.username, 'pricil');
    expect(profile.email, 'pricil@example.test');
    expect(profile.accountRole, 'employee');
  });

  test('returns absent values for incomplete nested resources', () {
    final profile = EmployeeProfileViewData.fromResource({
      'employee': {'position': 'Barista'},
      'account': {'role': 'employee'},
    });

    expect(profile.employeeCode, isNull);
    expect(profile.fullName, isNull);
    expect(profile.position, 'Barista');
    expect(profile.username, isNull);
    expect(profile.accountRole, 'employee');
  });

  test('does not treat an employee position as an account role', () {
    final profile = EmployeeProfileViewData.fromResource({
      'employee': {'position': 'Cashier'},
      'account': {'username': 'staff'},
    });

    expect(profile.position, 'Cashier');
    expect(profile.accountRole, isNull);
  });
}
