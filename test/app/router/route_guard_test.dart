import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/router/route_guard.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';

void main() {
  group('routeGuardRedirect', () {
    test('sends an unauthenticated user to login', () {
      expect(
        routeGuardRedirect(
          session: SessionState(status: SessionStatus.unauthenticated),
          location: '/employee/home',
        ),
        '/login',
      );
    });

    test('holds startup and pending sessions on the loading route', () {
      for (final status in [
        SessionStatus.initializing,
        SessionStatus.pendingValidation,
      ]) {
        expect(
          routeGuardRedirect(
            session: SessionState(status: status),
            location: '/employee/home',
          ),
          '/auth/loading',
        );
      }
    });

    test('does not loop when a session is pending on the loading route', () {
      expect(
        routeGuardRedirect(
          session: SessionState(status: SessionStatus.pendingValidation),
          location: '/auth/loading',
        ),
        isNull,
      );
    });

    test('sends expired sessions to login and session errors to recovery', () {
      expect(
        routeGuardRedirect(
          session: SessionState(status: SessionStatus.expired),
          location: '/employee/home',
        ),
        '/login',
      );
      expect(
        routeGuardRedirect(
          session: SessionState(status: SessionStatus.error),
          location: '/employee/home',
        ),
        '/auth/session-unavailable',
      );
    });

    test('redirects an Employee whose local absolute deadline has elapsed', () {
      final expiry = DateTime.utc(2026, 11, 29, 12);
      final session = SessionState(
        status: SessionStatus.authenticated,
        serverUserId: 'server-user-1',
        serverRole: 'employee',
        localExpiresAt: expiry,
      );
      expect(
        routeGuardRedirect(
          session: session,
          location: '/employee/home',
          now: expiry,
        ),
        '/login',
      );
      expect(
        routeGuardRedirect(session: session, location: '/login', now: expiry),
        isNull,
      );
    });

    test('allows employee-style roles only on employee routes', () {
      expect(
        routeGuardRedirect(
          session: _authenticated('employee'),
          location: '/employee/profile',
        ),
        isNull,
      );
      expect(
        routeGuardRedirect(
          session: _authenticated('employee'),
          location: '/employee/schedules/7',
        ),
        isNull,
      );
      expect(
        routeGuardRedirect(
          session: _authenticated('cashier'),
          location: '/employee/schedules/7',
        ),
        '/unsupported-access',
      );
      expect(
        routeGuardRedirect(
          session: _authenticated('employee'),
          location: '/employee/responsive-preview',
        ),
        isNull,
      );
      expect(
        routeGuardRedirect(
          session: _authenticated('cashier'),
          location: '/employee/responsive-preview',
        ),
        '/unsupported-access',
      );
      for (final role in ['admin', 'owner']) {
        final ownLanding = role == 'admin' ? '/admin/home' : '/owner/home';
        final otherLanding = role == 'admin' ? '/owner/home' : '/admin/home';
        expect(
          routeGuardRedirect(
            session: _authenticated(role),
            location: ownLanding,
          ),
          '/unsupported-access',
        );
        expect(
          routeGuardRedirect(
            session: _authenticated(role),
            location: '/employee/home',
          ),
          '/unsupported-access',
        );
        expect(
          routeGuardRedirect(
            session: _authenticated(role),
            location: otherLanding,
          ),
          '/unsupported-access',
        );
      }
    });

    test('allows cashier only on cashier routes and does not open POS', () {
      final session = _authenticated('cashier');

      expect(
        routeGuardRedirect(session: session, location: '/cashier/standby'),
        isNull,
      );
      expect(
        routeGuardRedirect(session: session, location: '/employee/home'),
        '/unsupported-access',
      );
      expect(
        routeGuardRedirect(session: session, location: '/cashier/pos'),
        '/cashier/standby',
      );
      expect(
        routeGuardRedirect(
          session: session,
          location: '/cashier/pos',
          hasActiveCashierShift: true,
        ),
        isNull,
      );
      expect(
        routeGuardRedirect(
          session: session,
          location: '/cashier/standby',
          hasActiveCashierShift: true,
        ),
        '/cashier/pos',
      );
    });

    test('sends unknown or missing roles to unsupported access', () {
      for (final role in ['regional_manager', null]) {
        expect(
          routeGuardRedirect(
            session: _authenticated(role),
            location: '/employee/home',
          ),
          '/unsupported-access',
        );
      }
    });

    test('authenticated root and public routes go to the workspace entry', () {
      expect(
        routeGuardRedirect(session: _authenticated('employee'), location: '/'),
        '/employee/home',
      );
      expect(
        routeGuardRedirect(
          session: _authenticated('cashier'),
          location: '/login',
        ),
        '/cashier/standby',
      );
      expect(
        routeGuardRedirect(
          session: _authenticated('admin'),
          location: '/auth/session-unavailable',
        ),
        '/unsupported-access',
      );
    });
  });
}

SessionState _authenticated(String? role) => SessionState(
  status: SessionStatus.authenticated,
  serverUserId: 'server-user-1',
  serverRole: role,
  localExpiresAt: role == 'employee' ? DateTime.utc(2027, 1, 1) : null,
);
