import 'dart:async';

import '../../../core/network/connectivity/network_connectivity.dart';
import '../../../core/session/session_state.dart';

typedef EmployeeSessionReader = SessionState? Function();
typedef EmployeeConnectivityReader = Future<NetworkConnectivityStatus> Function();
typedef EmployeeRefreshCallback = void Function(String ownerUserId);

/// Triggers controlled, debounced refresh of Employee GET reads when
/// connectivity recovers from offline to online while the app is foregrounded
/// and an Employee session is active.
class EmployeeForegroundRefresh {
  EmployeeForegroundRefresh({
    required this.readSession,
    required this.checkConnectivity,
    required this.onRefresh,
    this.debounceDuration = const Duration(milliseconds: 500),
  });

  final EmployeeSessionReader readSession;
  final EmployeeConnectivityReader checkConnectivity;
  final EmployeeRefreshCallback onRefresh;
  final Duration debounceDuration;

  bool _isForeground = true;
  bool? _wasOffline;
  bool _pendingRefreshOnResume = false;
  Timer? _debounceTimer;

  void appBecameInactive() {
    _isForeground = false;
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  Future<void> appResumed() async {
    _isForeground = true;
    if (!_pendingRefreshOnResume) return;
    try {
      final status = await checkConnectivity();
      if (!_isForeground) return;
      if (status.hasNetworkInterface) {
        _pendingRefreshOnResume = false;
        _wasOffline = false;
        _scheduleRefresh();
      }
    } on Object {
      // Keep pending flag so the next foreground opportunity can try again.
    }
  }

  void connectivityChanged(NetworkConnectivityStatus status) {
    final isOffline = !status.hasNetworkInterface;
    final recoveredFromOffline = _wasOffline == true && !isOffline;
    _wasOffline = isOffline;

    if (isOffline) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      return;
    }

    if (!recoveredFromOffline) return;

    if (!_isForeground) {
      _pendingRefreshOnResume = true;
      return;
    }

    _pendingRefreshOnResume = false;
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _debounceTimer?.cancel();
    if (debounceDuration == Duration.zero) {
      _triggerIfEligible();
      return;
    }
    _debounceTimer = Timer(debounceDuration, _triggerIfEligible);
  }

  void _triggerIfEligible() {
    _debounceTimer = null;
    if (!_isForeground) {
      _pendingRefreshOnResume = true;
      return;
    }
    final session = readSession();
    final ownerId = session?.serverUserId?.trim();
    if (session?.status != SessionStatus.authenticated ||
        session?.serverRole != 'employee' ||
        ownerId == null ||
        ownerId.isEmpty) {
      return;
    }
    onRefresh(ownerId);
  }

  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }
}

