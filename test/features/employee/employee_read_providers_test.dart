import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';

void main() {
  test(
    'provides the server user ID only for an authenticated session',
    () async {
      final container = ProviderContainer(
        overrides: [
          sessionManagerProvider.overrideWith(_AuthenticatedSession.new),
        ],
      );
      addTearDown(container.dispose);

      await container.read(sessionManagerProvider.future);

      expect(container.read(employeeReadOwnerProvider), 'server-user-1');
    },
  );

  test('does not provide an owner for an unauthenticated session', () async {
    final container = ProviderContainer(
      overrides: [
        sessionManagerProvider.overrideWith(_UnauthenticatedSession.new),
      ],
    );
    addTearDown(container.dispose);

    await container.read(sessionManagerProvider.future);

    expect(container.read(employeeReadOwnerProvider), isNull);
  });
}

class _AuthenticatedSession extends SessionManager {
  @override
  Future<SessionState> build() async => SessionState(
    status: SessionStatus.authenticated,
    serverUserId: 'server-user-1',
    serverRole: 'employee',
  );
}

class _UnauthenticatedSession extends SessionManager {
  @override
  Future<SessionState> build() async =>
      SessionState(status: SessionStatus.unauthenticated);
}
