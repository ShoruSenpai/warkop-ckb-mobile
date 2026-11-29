import '../domain/login_credentials.dart';

final class LoginRequestDto {
  const LoginRequestDto({
    required this.email,
    required this.password,
    required this.deviceName,
    this.deviceId,
    this.replaceSession,
  });

  factory LoginRequestDto.fromCredentials(
    LoginCredentials credentials, {
    String? deviceId,
  }) => LoginRequestDto(
    email: credentials.email,
    password: credentials.password,
    deviceName: credentials.deviceName,
    deviceId: deviceId ?? credentials.deviceId,
    replaceSession: credentials.replaceSession,
  );

  final String email;
  final String password;
  final String deviceName;
  final String? deviceId;
  final bool? replaceSession;

  Map<String, Object?> toJson() => {
    'email': email,
    'password': password,
    'device_name': deviceName,
    if (deviceId != null) 'device_id': deviceId,
    if (replaceSession != null) 'replace_session': replaceSession,
  };
}
