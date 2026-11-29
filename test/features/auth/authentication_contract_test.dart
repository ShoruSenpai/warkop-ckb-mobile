import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/features/auth/data/login_request_dto.dart';
import 'package:warkop_ckb_mobile/features/auth/data/login_response_dto.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';

void main() {
  group('LoginRequestDto', () {
    test('maps credentials to Laravel login field names', () {
      const credentials = LoginCredentials(
        email: 'employee@example.test',
        password: 'temporary-test-password',
        deviceName: 'mobile',
        deviceId: '9cf8057a-d946-4d89-b5b8-cbe289895dbc',
        replaceSession: false,
      );

      final request = LoginRequestDto.fromCredentials(credentials);

      expect(request.toJson(), {
        'email': 'employee@example.test',
        'password': 'temporary-test-password',
        'device_name': 'mobile',
        'device_id': '9cf8057a-d946-4d89-b5b8-cbe289895dbc',
        'replace_session': false,
      });
    });

    test('omits Employee-only optional fields when not supplied', () {
      const credentials = LoginCredentials(
        email: 'owner@example.test',
        password: 'temporary-test-password',
        deviceName: 'mobile',
      );

      final payload = LoginRequestDto.fromCredentials(credentials).toJson();

      expect(payload, {
        'email': 'owner@example.test',
        'password': 'temporary-test-password',
        'device_name': 'mobile',
      });
    });
  });

  group('LoginResponseDto', () {
    test('maps server role and employee profile as separate identity data', () {
      final response = LoginResponseDto.fromJson(_employeeLoginResponse);
      final user = response.toDomain();

      expect(response.accessToken, 'opaque-fake-token');
      expect(user, isA<AuthenticatedUser>());
      expect(user.id, '42');
      expect(user.role.kind, AccountRoleKind.employee);
      expect(user.employeeProfile?.employeeCode, 'EMP-042');
      expect(user.employeeProfile?.fullName, 'Dewi Contoh');
      expect(user.employeeProfile?.position, 'Supervisor');
      expect(user.role.kind, isNot(AccountRoleKind.unsupported));
    });

    test('preserves an unknown non-empty server role as unsupported', () {
      final response = _responseWithUser({
        'id': 7,
        'username': 'auditor',
        'email': 'audit@example.test',
        'role': 'auditor',
        'employee_info': null,
      });

      final user = LoginResponseDto.fromJson(response).toDomain();

      expect(user.role.kind, AccountRoleKind.unsupported);
      expect(user.role.serverValue, 'auditor');
      expect(user.employeeProfile, isNull);
    });

    test('allows a non-Employee account with no employee profile', () {
      final response = _responseWithUser({
        'id': 1,
        'username': 'owner',
        'email': 'owner@example.test',
        'role': 'owner',
        'employee_info': null,
      });

      final user = LoginResponseDto.fromJson(response).toDomain();

      expect(user.role.kind, AccountRoleKind.owner);
      expect(user.employeeProfile, isNull);
    });

    test('rejects incomplete identity rather than inventing defaults', () {
      final response = _responseWithUser({
        'id': 42,
        'username': 'employee',
        'email': 'employee@example.test',
        'employee_info': null,
      });

      expect(() => LoginResponseDto.fromJson(response), throwsFormatException);
    });

    test('rejects a malformed success envelope', () {
      expect(
        () => LoginResponseDto.fromJson({'success': true, 'data': []}),
        throwsFormatException,
      );
    });
  });
}

const _employeeLoginResponse = <String, Object?>{
  'success': true,
  'message': 'Login success.',
  'data': {
    'token': 'opaque-fake-token',
    'user': {
      'id': 42,
      'username': 'dewi',
      'email': 'employee@example.test',
      'role': 'employee',
      'employee_info': {
        'employee_code': 'EMP-042',
        'full_name': 'Dewi Contoh',
        'position': 'Supervisor',
      },
    },
  },
};

Map<String, Object?> _responseWithUser(Map<String, Object?> user) => {
  'success': true,
  'message': 'Login success.',
  'data': {'token': 'opaque-fake-token', 'user': user},
};
