import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/session/session_repository.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';

void main() {
  group('SessionStatus', () {
    test('exposes the six session lifecycle states', () {
      expect(SessionStatus.values, [
        SessionStatus.initializing,
        SessionStatus.unauthenticated,
        SessionStatus.pendingValidation,
        SessionStatus.authenticated,
        SessionStatus.expired,
        SessionStatus.error,
      ]);
    });
  });

  group('SessionState', () {
    test('holds server identity and role for an authenticated session', () {
      final authenticated = SessionState(
        status: SessionStatus.authenticated,
        serverUserId: 'server-user-42',
        serverRole: 'employee',
      );
      final pending = SessionState(status: SessionStatus.pendingValidation);

      expect(authenticated.serverUserId, 'server-user-42');
      expect(authenticated.serverRole, 'employee');
      expect(pending.serverUserId, isNull);
    });

    test('rejects a blank server user ID for an authenticated state', () {
      expect(
        () => SessionState(
          status: SessionStatus.authenticated,
          serverUserId: ' ',
        ),
        throwsArgumentError,
      );
    });
  });

  group('SessionValidationResult', () {
    test('distinguishes validated identity from server expiry', () {
      const validated = SessionValidationResult.validated(
        serverUserId: 'server-user-42',
        serverRole: 'employee',
      );
      const expired = SessionValidationResult.expired();

      expect(validated, isA<SessionValidated>());
      expect((validated as SessionValidated).serverUserId, 'server-user-42');
      expect(expired, isA<SessionExpired>());
    });
  });
}
