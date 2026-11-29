sealed class SessionValidationResult {
  const SessionValidationResult();

  const factory SessionValidationResult.validated({
    required String serverUserId,
    required String serverRole,
  }) = SessionValidated;

  const factory SessionValidationResult.expired() = SessionExpired;
}

final class SessionValidated extends SessionValidationResult {
  const SessionValidated({
    required this.serverUserId,
    required this.serverRole,
  });

  final String serverUserId;
  final String serverRole;
}

final class SessionExpired extends SessionValidationResult {
  const SessionExpired();
}

abstract interface class SessionRepository {
  Future<SessionValidationResult> validateCurrentSession();
}

class SessionValidationUnavailableException implements Exception {
  const SessionValidationUnavailableException();

  @override
  String toString() => 'Session validation is unavailable.';
}
