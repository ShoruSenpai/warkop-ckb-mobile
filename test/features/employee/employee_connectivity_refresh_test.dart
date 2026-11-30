import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_foreground_refresh.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a session for testing. Only authenticated sessions carry userId/role.
SessionState _employeeSession({
  SessionStatus status = SessionStatus.authenticated,
  String role = 'employee',
  String userId = 'user-42',
}) {
  if (status == SessionStatus.authenticated) {
    return SessionState(
      status: status,
      serverRole: role,
      serverUserId: userId.isNotEmpty ? userId : 'user-fallback',
    );
  }
  return SessionState(status: status);
}

NetworkConnectivityStatus _status(bool hasInterface) =>
    NetworkConnectivityStatus.fromResults(
      hasInterface
          ? [ConnectivityResult.wifi]
          : [ConnectivityResult.none],
    );

/// Build a [EmployeeForegroundRefresh] with zero debounce so tests stay sync.
EmployeeForegroundRefresh _build({
  SessionState? session,
  bool connectivity = true,
  required void Function(String) onRefresh,
}) {
  return EmployeeForegroundRefresh(
    readSession: () => session,
    checkConnectivity: () async => _status(connectivity),
    onRefresh: onRefresh,
    debounceDuration: Duration.zero,
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('EmployeeForegroundRefresh — connectivity transitions', () {
    test('offline→online triggers onRefresh for authenticated employee', () {
      final calls = <String>[];
      final refresh = _build(
        session: _employeeSession(),
        onRefresh: calls.add,
      );

      refresh.connectivityChanged(_status(false)); // go offline
      refresh.connectivityChanged(_status(true)); // recover

      expect(calls, ['user-42']);
      refresh.dispose();
    });

    test('online→online (no prior offline) does NOT trigger onRefresh', () {
      final calls = <String>[];
      final refresh = _build(
        session: _employeeSession(),
        onRefresh: calls.add,
      );

      // First event: online but _wasOffline is null (no transition recorded)
      refresh.connectivityChanged(_status(true));
      // Second event: still online
      refresh.connectivityChanged(_status(true));

      expect(calls, isEmpty);
      refresh.dispose();
    });

    test('repeated offline→online bursts fire only once per transition', () {
      final calls = <String>[];
      final refresh = _build(
        session: _employeeSession(),
        onRefresh: calls.add,
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true)); // triggers
      refresh.connectivityChanged(_status(true)); // no transition → no trigger

      expect(calls, hasLength(1));
      refresh.dispose();
    });

    test('no refresh when session role is cashier', () {
      final calls = <String>[];
      final refresh = _build(
        session: SessionState(
          status: SessionStatus.authenticated,
          serverRole: 'cashier',
          serverUserId: 'cashier-1',
        ),
        onRefresh: calls.add,
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true));

      expect(calls, isEmpty);
      refresh.dispose();
    });

    test('no refresh when session is unauthenticated', () {
      final calls = <String>[];
      final refresh = _build(
        session: SessionState(status: SessionStatus.unauthenticated),
        onRefresh: calls.add,
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true));

      expect(calls, isEmpty);
      refresh.dispose();
    });

    test('no refresh when session is null (not logged in)', () {
      final calls = <String>[];
      final refresh = _build(
        session: null,
        onRefresh: calls.add,
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true));

      expect(calls, isEmpty);
      refresh.dispose();
    });

    test('no refresh when ownerUserId is empty', () {
      // We cannot create an authenticated session with an empty userId
      // (SessionState enforces non-empty). Instead, test with null session.
      final calls = <String>[];
      final refresh = _build(
        session: null, // No session → ownerId is null/empty
        onRefresh: calls.add,
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true));

      expect(calls, isEmpty);
      refresh.dispose();
    });

    test('debounce: rapid consecutive events fire onRefresh only once',
        () async {
      final calls = <String>[];
      // Use non-zero debounce for this test to verify debouncing behaviour.
      final refresh = EmployeeForegroundRefresh(
        readSession: () => _employeeSession(),
        checkConnectivity: () async => _status(true),
        onRefresh: calls.add,
        debounceDuration: const Duration(milliseconds: 50),
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true)); // debounce starts

      // Simulate another offline→online before debounce fires.
      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true)); // restarts debounce

      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(calls, hasLength(1));
      refresh.dispose();
    });
  });

  group('EmployeeForegroundRefresh — background/foreground', () {
    test(
      'offline→online while backgrounded sets pendingRefresh; fires on resume',
      () async {
        final calls = <String>[];
        final refresh = _build(
          session: _employeeSession(),
          onRefresh: calls.add,
        );

        refresh.connectivityChanged(_status(false)); // go offline
        refresh.appBecameInactive(); // background
        refresh.connectivityChanged(_status(true)); // recover while background

        // No refresh yet — still backgrounded.
        expect(calls, isEmpty);

        await refresh.appResumed();

        expect(calls, ['user-42']);
        refresh.dispose();
      },
    );

    test('no pending refresh if already online when backgrounded', () async {
      final calls = <String>[];
      final refresh = _build(
        session: _employeeSession(),
        onRefresh: calls.add,
      );

      // Online from the start.
      refresh.connectivityChanged(_status(true));
      refresh.appBecameInactive();
      await refresh.appResumed();

      expect(calls, isEmpty);
      refresh.dispose();
    });

    test('going background cancels an in-flight debounce', () async {
      final calls = <String>[];
      final refresh = EmployeeForegroundRefresh(
        readSession: () => _employeeSession(),
        checkConnectivity: () async => _status(true),
        onRefresh: calls.add,
        debounceDuration: const Duration(milliseconds: 100),
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true)); // debounce started

      refresh.appBecameInactive(); // cancels debounce

      await Future<void>.delayed(const Duration(milliseconds: 150));
      // Debounce was cancelled — callback should not have fired while backgrounded.
      // (pendingRefreshOnResume would fire it on resume instead.)
      expect(calls, isEmpty);
      refresh.dispose();
    });

    test(
      'resume without pending refresh does nothing',
      () async {
        final calls = <String>[];
        final refresh = _build(
          session: _employeeSession(),
          onRefresh: calls.add,
        );

        refresh.appBecameInactive();
        await refresh.appResumed();

        expect(calls, isEmpty);
        refresh.dispose();
      },
    );

    test(
      'pending refresh on resume does not fire if connectivity still down',
      () async {
        final calls = <String>[];
        // checkConnectivity returns offline.
        final refresh = EmployeeForegroundRefresh(
          readSession: () => _employeeSession(),
          checkConnectivity: () async => _status(false),
          onRefresh: calls.add,
          debounceDuration: Duration.zero,
        );

        refresh.connectivityChanged(_status(false));
        refresh.appBecameInactive();
        refresh.connectivityChanged(_status(true)); // sets pending

        await refresh.appResumed(); // checkConnectivity says still offline

        expect(calls, isEmpty);
        refresh.dispose();
      },
    );
  });

  group('EmployeeForegroundRefresh — dispose', () {
    test('dispose cancels pending debounce and prevents future callbacks',
        () async {
      final calls = <String>[];
      final refresh = EmployeeForegroundRefresh(
        readSession: () => _employeeSession(),
        checkConnectivity: () async => _status(true),
        onRefresh: calls.add,
        debounceDuration: const Duration(milliseconds: 100),
      );

      refresh.connectivityChanged(_status(false));
      refresh.connectivityChanged(_status(true)); // debounce started

      refresh.dispose(); // should cancel timer

      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(calls, isEmpty);
    });
  });
}
