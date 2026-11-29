import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/session/local_session_policy.dart';

void main() {
  const policy = LocalSessionPolicy();
  final loginAt = DateTime.utc(2026, 11, 29, 12);

  test('Employee session remains valid just before 1440 minutes', () {
    expect(
      policy.isExpired(
        role: 'employee',
        loginAt: loginAt,
        now: loginAt
            .add(employeeLocalSessionWindow)
            .subtract(const Duration(microseconds: 1)),
      ),
      isFalse,
    );
  });

  test('Employee session expires exactly at 1440 minutes', () {
    expect(
      policy.isExpired(
        role: 'employee',
        loginAt: loginAt,
        now: loginAt.add(employeeLocalSessionWindow),
      ),
      isTrue,
    );
  });

  test('Employee session expires after 1440 minutes and rejects bad time', () {
    expect(
      policy.isExpired(
        role: 'employee',
        loginAt: loginAt,
        now: loginAt
            .add(employeeLocalSessionWindow)
            .add(const Duration(seconds: 1)),
      ),
      isTrue,
    );
    expect(
      policy.isExpired(role: 'employee', loginAt: null, now: loginAt),
      isTrue,
    );
    expect(
      policy.isExpired(
        role: 'employee',
        loginAt: loginAt.add(const Duration(minutes: 1)),
        now: loginAt,
      ),
      isTrue,
    );
  });

  test('Cashier has no local expiry regardless of elapsed time', () {
    expect(
      policy.isExpired(
        role: 'cashier',
        loginAt: loginAt,
        now: loginAt.add(const Duration(days: 3650)),
      ),
      isFalse,
    );
  });

  test('unsupported roles are expired by default', () {
    expect(
      policy.isExpired(role: 'admin', loginAt: loginAt, now: loginAt),
      isTrue,
    );
  });
}
