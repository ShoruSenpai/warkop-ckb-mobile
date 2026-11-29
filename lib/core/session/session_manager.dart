import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_exception.dart';
import '../storage/secure/secure_storage_keys.dart';
import '../storage/secure/secure_storage_provider.dart';
import '../storage/secure/secure_storage_service.dart';
import 'local_session_policy.dart';
import 'session_repository.dart';
import 'session_state.dart';

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => const UnavailableSessionRepository(),
);

final sessionManagerProvider =
    AsyncNotifierProvider<SessionManager, SessionState>(SessionManager.new);

class SessionManager extends AsyncNotifier<SessionState> {
  int _operationGeneration = 0;
  SessionState _latestState = SessionState(status: SessionStatus.initializing);
  final LocalSessionPolicy _localPolicy = const LocalSessionPolicy();
  DateTime Function() _now = DateTime.now;
  DateTime? _employeeSessionStartedAt;
  Timer? _employeeExpiryTimer;
  Future<void>? _unauthorizedCleanup;

  @override
  Future<SessionState> build() async {
    final operation = ++_operationGeneration;
    _now = ref.watch(sessionClockProvider);
    ref.onDispose(_cancelEmployeeExpiryTimer);
    _publish(_latestState = SessionState(status: SessionStatus.initializing));
    String? storedRole;
    String? storedUserId;
    DateTime? startedAt;

    try {
      final storage = ref.watch(secureStorageServiceProvider);
      final repository = ref.watch(sessionRepositoryProvider);
      final token = (await storage.read(key: SecureStorageKeys.accessToken))
          ?.trim();

      if (operation != _operationGeneration) return _latestState;
      if (token == null || token.isEmpty) {
        _employeeSessionStartedAt = null;
        _cancelEmployeeExpiryTimer();
        return _publish(SessionState(status: SessionStatus.unauthenticated));
      }

      storedRole = await storage.read(key: SecureStorageKeys.localRole);
      storedUserId = await storage.read(key: SecureStorageKeys.localUserId);
      startedAt = await _readEmployeeSessionStart(storage);
      final legacyActivity = await storage.read(
        key: SecureStorageKeys.lastUserActivityAt,
      );
      if (legacyActivity != null) {
        await _clearLocalSessionData(storage);
        if (operation != _operationGeneration) return _latestState;
        return _publish(SessionState(status: SessionStatus.expired));
      }
      if (storedRole == 'employee' &&
          _localPolicy.isExpired(
            role: 'employee',
            loginAt: startedAt,
            now: _now(),
          )) {
        await _clearLocalSessionData(storage);
        if (operation != _operationGeneration) return _latestState;
        return _publish(SessionState(status: SessionStatus.expired));
      }

      _publish(SessionState(status: SessionStatus.pendingValidation));
      final result = await repository.validateCurrentSession();

      if (operation != _operationGeneration) return _latestState;
      if (result case SessionValidated(
        :final serverUserId,
        :final serverRole,
      )) {
        if (serverUserId.trim().isEmpty || serverRole.trim().isEmpty) {
          return _publish(SessionState(status: SessionStatus.error));
        }
        final normalizedRole = serverRole.trim();
        if (normalizedRole != 'employee' && normalizedRole != 'cashier') {
          await _clearLocalSessionData(storage);
          if (operation != _operationGeneration) return _latestState;
          return _publish(SessionState(status: SessionStatus.unauthenticated));
        }
        final employeeStartedAt = normalizedRole == 'employee'
            ? await _readEmployeeSessionStart(storage)
            : null;
        if (normalizedRole == 'employee') {
          if (_localPolicy.isExpired(
            role: normalizedRole,
            loginAt: employeeStartedAt,
            now: _now(),
          )) {
            await _clearLocalSessionData(storage);
            if (operation != _operationGeneration) return _latestState;
            return _publish(SessionState(status: SessionStatus.expired));
          }
          _employeeSessionStartedAt = employeeStartedAt;
          _scheduleEmployeeExpiry(employeeStartedAt!);
        } else {
          _employeeSessionStartedAt = null;
          _cancelEmployeeExpiryTimer();
          await storage.delete(key: SecureStorageKeys.employeeSessionStartedAt);
        }
        await _writeLocalIdentity(
          storage,
          userId: serverUserId,
          role: normalizedRole,
        );
        return _publish(
          SessionState(
            status: SessionStatus.authenticated,
            serverUserId: serverUserId,
            serverRole: normalizedRole,
            localExpiresAt: normalizedRole == 'employee'
                ? employeeSessionExpiry(employeeStartedAt!)
                : null,
            serverValidated: true,
          ),
        );
      }

      await _clearLocalSessionData(storage);
      if (operation != _operationGeneration) return _latestState;
      return _publish(SessionState(status: SessionStatus.expired));
    } on UnauthorizedException {
      if (operation != _operationGeneration) return _latestState;
      await _clearLocalSessionData(ref.read(secureStorageServiceProvider));
      if (operation != _operationGeneration) return _latestState;
      return _publish(SessionState(status: SessionStatus.expired));
    } on SessionValidationUnavailableException {
      return _restoreLocalSession(
        operation: operation,
        storage: ref.read(secureStorageServiceProvider),
        role: storedRole,
        userId: storedUserId,
        sessionStartedAt: startedAt,
      );
    } on NetworkException {
      return _restoreLocalSession(
        operation: operation,
        storage: ref.read(secureStorageServiceProvider),
        role: storedRole,
        userId: storedUserId,
        sessionStartedAt: startedAt,
      );
    } on TimeoutException {
      return _restoreLocalSession(
        operation: operation,
        storage: ref.read(secureStorageServiceProvider),
        role: storedRole,
        userId: storedUserId,
        sessionStartedAt: startedAt,
      );
    } catch (_) {
      if (operation != _operationGeneration) return _latestState;
      return _publish(SessionState(status: SessionStatus.error));
    }
  }

  /// Starts a session only after the login repository has accepted the
  /// credentials and securely stored the returned token.
  Future<void> establishAfterLogin({
    required String serverUserId,
    required String serverRole,
  }) async {
    final userId = serverUserId.trim();
    final role = serverRole.trim();
    if (userId.isEmpty || role.isEmpty) {
      throw ArgumentError('A login session requires a user ID and role.');
    }
    if (role != 'employee' && role != 'cashier') {
      throw ArgumentError.value(role, 'serverRole', 'has no mobile workspace');
    }
    _operationGeneration++;
    _cancelEmployeeExpiryTimer();
    final storage = ref.read(secureStorageServiceProvider);
    try {
      await storage.delete(key: SecureStorageKeys.lastUserActivityAt);
      await _writeLocalIdentity(storage, userId: userId, role: role);
      if (role == 'employee') {
        final sessionStartedAt = _now().toUtc();
        await storage.write(
          key: SecureStorageKeys.employeeSessionStartedAt,
          value: sessionStartedAt.toIso8601String(),
        );
        _employeeSessionStartedAt = sessionStartedAt;
        _scheduleEmployeeExpiry(sessionStartedAt);
      } else {
        _employeeSessionStartedAt = null;
        await storage.delete(key: SecureStorageKeys.employeeSessionStartedAt);
      }
    } catch (_) {
      await _deleteTokenAndActivityBestEffort(storage);
      _employeeSessionStartedAt = null;
      _publish(SessionState(status: SessionStatus.error));
      rethrow;
    }
    _publish(
      SessionState(
        status: SessionStatus.authenticated,
        serverUserId: userId,
        serverRole: role,
        localExpiresAt: role == 'employee'
            ? employeeSessionExpiry(_employeeSessionStartedAt!)
            : null,
        serverValidated: true,
      ),
    );
  }

  /// Updates routing state after the authentication repository has completed
  /// its remote-first logout and removed the local token.
  Future<void> markUnauthenticatedAfterLogout() async {
    _operationGeneration++;
    _cancelEmployeeExpiryTimer();
    _employeeSessionStartedAt = null;
    try {
      await _clearLocalSessionData(ref.read(secureStorageServiceProvider));
    } catch (_) {
      // Logout state must not be held open by metadata cleanup failure.
    }
    _publish(SessionState(status: SessionStatus.unauthenticated));
  }

  Future<void> logout() async {
    final operation = ++_operationGeneration;
    _cancelEmployeeExpiryTimer();
    try {
      await _clearLocalSessionData(ref.read(secureStorageServiceProvider));
      if (operation != _operationGeneration) return;
      _publish(SessionState(status: SessionStatus.unauthenticated));
    } catch (_) {
      if (operation != _operationGeneration) return;
      _publish(SessionState(status: SessionStatus.error));
    }
    _employeeSessionStartedAt = null;
  }

  Future<void> expireAfterUnauthorized({
    required String expectedServerUserId,
  }) async {
    final activeCleanup = _unauthorizedCleanup;
    if (activeCleanup != null) return activeCleanup;
    final expectedOwner = expectedServerUserId.trim();
    if (expectedOwner.isEmpty ||
        _latestState.status != SessionStatus.authenticated ||
        _latestState.serverUserId != expectedOwner) {
      return;
    }
    final operation = ++_operationGeneration;
    _cancelEmployeeExpiryTimer();
    final cleanup = _clearAfterUnauthorized(operation);
    _unauthorizedCleanup = cleanup;
    try {
      await cleanup;
    } finally {
      if (identical(_unauthorizedCleanup, cleanup)) _unauthorizedCleanup = null;
    }
  }

  /// Compatibility hook for activity observers. Activity never extends a
  /// local or server session; it only checks the fixed Employee deadline.
  Future<void> recordUserActivity() => expireIfInactive();

  /// Checks the absolute Employee login deadline. Safe on resume/navigation.
  Future<void> expireIfInactive() async {
    final current = _latestState;
    if (current.status != SessionStatus.authenticated ||
        current.serverRole != 'employee') {
      return;
    }
    final sessionStartedAt = _employeeSessionStartedAt;
    if (_localPolicy.isExpired(
      role: 'employee',
      loginAt: sessionStartedAt,
      now: _now(),
    )) {
      final operation = ++_operationGeneration;
      _cancelEmployeeExpiryTimer();
      try {
        await _clearLocalSessionData(ref.read(secureStorageServiceProvider));
        if (operation != _operationGeneration) return;
        _publish(SessionState(status: SessionStatus.expired));
      } catch (_) {
        if (operation != _operationGeneration) return;
        _publish(SessionState(status: SessionStatus.error));
      }
      return;
    }
    if (sessionStartedAt != null) _scheduleEmployeeExpiry(sessionStartedAt);
  }

  Future<void> _clearAfterUnauthorized(int operation) async {
    try {
      await _clearLocalSessionData(ref.read(secureStorageServiceProvider));
      if (operation != _operationGeneration) return;
      _publish(SessionState(status: SessionStatus.expired));
    } catch (_) {
      if (operation != _operationGeneration) return;
      _publish(SessionState(status: SessionStatus.error));
    }
  }

  Future<SessionState> _restoreLocalSession({
    required int operation,
    required SecureStorageService storage,
    required String? role,
    required String? userId,
    required DateTime? sessionStartedAt,
  }) async {
    if (operation != _operationGeneration) return _latestState;
    final normalizedRole = role?.trim();
    final normalizedUserId = userId?.trim();
    if (normalizedUserId == null ||
        normalizedUserId.isEmpty ||
        normalizedRole == null ||
        normalizedRole.isEmpty) {
      return _publish(SessionState(status: SessionStatus.error));
    }
    if (normalizedRole != 'employee' && normalizedRole != 'cashier') {
      await _clearLocalSessionData(storage);
      if (operation != _operationGeneration) return _latestState;
      return _publish(SessionState(status: SessionStatus.unauthenticated));
    }

    if (normalizedRole == 'employee') {
      if (_localPolicy.isExpired(
        role: normalizedRole,
        loginAt: sessionStartedAt,
        now: _now(),
      )) {
        await _clearLocalSessionData(storage);
        if (operation != _operationGeneration) return _latestState;
        return _publish(SessionState(status: SessionStatus.expired));
      }
      _employeeSessionStartedAt = sessionStartedAt;
      _scheduleEmployeeExpiry(sessionStartedAt!);
    } else {
      _employeeSessionStartedAt = null;
      _cancelEmployeeExpiryTimer();
    }

    return _publish(
      SessionState(
        status: SessionStatus.authenticated,
        serverUserId: normalizedUserId,
        serverRole: normalizedRole,
        localExpiresAt: normalizedRole == 'employee'
            ? employeeSessionExpiry(sessionStartedAt!)
            : null,
        serverValidated: false,
      ),
    );
  }

  Future<DateTime?> _readEmployeeSessionStart(
    SecureStorageService storage,
  ) async {
    final value = await storage.read(
      key: SecureStorageKeys.employeeSessionStartedAt,
    );
    final parsed = value == null ? null : DateTime.tryParse(value);
    if (parsed == null || !parsed.isUtc) return null;
    return parsed;
  }

  Future<void> _writeLocalIdentity(
    SecureStorageService storage, {
    required String userId,
    required String role,
  }) async {
    await storage.write(key: SecureStorageKeys.localUserId, value: userId);
    await storage.write(key: SecureStorageKeys.localRole, value: role);
  }

  void _scheduleEmployeeExpiry(DateTime sessionStartedAt) {
    _cancelEmployeeExpiryTimer();
    final remaining = employeeSessionExpiry(sessionStartedAt)
        .difference(_now().toUtc());
    _employeeExpiryTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () => unawaited(expireIfInactive()),
    );
  }

  DateTime employeeSessionExpiry(DateTime sessionStartedAt) =>
      sessionStartedAt.toUtc().add(employeeLocalSessionWindow);

  void _cancelEmployeeExpiryTimer() {
    _employeeExpiryTimer?.cancel();
    _employeeExpiryTimer = null;
  }

  Future<void> _clearLocalSessionData(SecureStorageService storage) async {
    _cancelEmployeeExpiryTimer();
    _employeeSessionStartedAt = null;
    await storage.delete(key: SecureStorageKeys.accessToken);
    await storage.delete(key: SecureStorageKeys.localRole);
    await storage.delete(key: SecureStorageKeys.localUserId);
    await storage.delete(key: SecureStorageKeys.employeeSessionStartedAt);
    await storage.delete(key: SecureStorageKeys.lastUserActivityAt);
  }

  Future<void> _deleteTokenAndActivityBestEffort(
    SecureStorageService storage,
  ) async {
    try {
      await _clearLocalSessionData(storage);
    } catch (_) {
      // Preserve the original secure-storage error.
    }
  }

  SessionState _publish(SessionState value) {
    _latestState = value;
    state = AsyncData(value);
    return value;
  }
}

class UnavailableSessionRepository implements SessionRepository {
  const UnavailableSessionRepository();

  @override
  Future<SessionValidationResult> validateCurrentSession() =>
      Future.error(const SessionValidationUnavailableException());
}
