import '../network/connectivity/network_connectivity.dart';
import '../session/session_state.dart';
import 'outbox_sync_coordinator.dart';

typedef CurrentSessionReader = Future<SessionState?> Function();
typedef ConnectivityReader = Future<NetworkConnectivityStatus> Function();
typedef ForegroundSyncAction = Future<OutboxSyncReport> Function({
  required SessionState session,
  required bool hasNetworkInterface,
});

class OutboxForegroundSync {
  OutboxForegroundSync({
    required this.readSession,
    required this.checkConnectivity,
    required this.sync,
  });

  final CurrentSessionReader readSession;
  final ConnectivityReader checkConnectivity;
  final ForegroundSyncAction sync;
  bool _isForeground = true;

  void appBecameInactive() => _isForeground = false;

  Future<void> appResumed() async {
    _isForeground = true;
    await _syncCurrentSession();
  }

  Future<void> sessionChanged(SessionState? session) async {
    if (!_isForeground || session?.status != SessionStatus.authenticated) {
      return;
    }
    await _syncWith(session!);
  }

  Future<void> connectivityChanged(NetworkConnectivityStatus status) async {
    if (!_isForeground || !status.hasNetworkInterface) return;
    await _syncCurrentSession(knownConnectivity: status);
  }

  Future<void> _syncCurrentSession({
    NetworkConnectivityStatus? knownConnectivity,
  }) async {
    try {
      final session = await readSession();
      if (session?.status != SessionStatus.authenticated) return;
      await _syncWith(session!, knownConnectivity: knownConnectivity);
    } on Object {
      // A foreground trigger must not turn infrastructure failures into an app crash.
    }
  }

  Future<void> _syncWith(
    SessionState session, {
    NetworkConnectivityStatus? knownConnectivity,
  }) async {
    try {
      final connectivity = knownConnectivity ?? await checkConnectivity();
      await sync(
        session: session,
        hasNetworkInterface: connectivity.hasNetworkInterface,
      );
    } on Object {
      // The next explicit foreground trigger can attempt again.
    }
  }
}
