enum SessionStatus {
  initializing,
  unauthenticated,
  pendingValidation,
  authenticated,
  expired,
  error,
}

class SessionState {
  SessionState({
    required this.status,
    String? serverUserId,
    String? serverRole,
    this.localExpiresAt,
    this.serverValidated = true,
  }) : serverUserId = serverUserId,
       serverRole = serverRole {
    final userId = serverUserId;
    if (status == SessionStatus.authenticated &&
        (userId == null || userId.trim().isEmpty)) {
      throw ArgumentError(
        'Authenticated sessions require a non-empty server user ID.',
      );
    }
    if (status != SessionStatus.authenticated && serverUserId != null) {
      throw ArgumentError(
        'Only authenticated sessions can contain a server user ID.',
      );
    }
    if (status != SessionStatus.authenticated && serverRole != null) {
      throw ArgumentError(
        'Only authenticated sessions can contain a server role.',
      );
    }
  }

  final SessionStatus status;
  final String? serverUserId;
  final String? serverRole;
  final DateTime? localExpiresAt;
  final bool serverValidated;
}
