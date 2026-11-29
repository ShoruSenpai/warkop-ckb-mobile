import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/core/sync/outbox_foreground_sync.dart';
import 'package:warkop_ckb_mobile/core/sync/outbox_sync_coordinator.dart';

void main() {
  test(
    'session, restored connectivity, and app resume trigger foreground sync',
    () async {
      SessionState? session = SessionState(
        status: SessionStatus.unauthenticated,
      );
      var connectivity = NetworkConnectivityStatus.fromResults([
        ConnectivityResult.none,
      ]);
      final attempts = <(String?, bool)>[];
      final foreground = OutboxForegroundSync(
        readSession: () async => session,
        checkConnectivity: () async => connectivity,
        sync: ({required session, required hasNetworkInterface}) async {
          attempts.add((session.serverUserId, hasNetworkInterface));
          return const OutboxSyncReport();
        },
      );

      final userA = SessionState(
        status: SessionStatus.authenticated,
        serverUserId: 'user-a',
      );
      session = userA;
      await foreground.sessionChanged(userA);
      expect(attempts, [('user-a', false)]);

      foreground.appBecameInactive();
      connectivity = NetworkConnectivityStatus.fromResults([
        ConnectivityResult.wifi,
      ]);
      await foreground.connectivityChanged(connectivity);
      expect(attempts, [('user-a', false)]);

      await foreground.appResumed();
      expect(attempts, [('user-a', false), ('user-a', true)]);
    },
  );

  test('unauthenticated sessions never trigger a delivery pass', () async {
    var calls = 0;
    final foreground = OutboxForegroundSync(
      readSession: () async =>
          SessionState(status: SessionStatus.pendingValidation),
      checkConnectivity: () async =>
          NetworkConnectivityStatus.fromResults([ConnectivityResult.wifi]),
      sync: ({required session, required hasNetworkInterface}) async {
        calls++;
        return const OutboxSyncReport();
      },
    );

    await foreground.appResumed();
    await foreground.connectivityChanged(
      NetworkConnectivityStatus.fromResults([ConnectivityResult.wifi]),
    );

    expect(calls, 0);
  });
}
