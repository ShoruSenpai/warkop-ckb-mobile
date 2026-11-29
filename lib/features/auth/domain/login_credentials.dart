final class LoginCredentials {
  const LoginCredentials({
    required this.email,
    required this.password,
    required this.deviceName,
    this.deviceId,
    this.replaceSession,
  });

  final String email;
  final String password;
  final String deviceName;
  final String? deviceId;
  final bool? replaceSession;
}
