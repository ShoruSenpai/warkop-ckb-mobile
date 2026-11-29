import '../../../core/errors/app_exception.dart';
import '../../../core/network/client/api_client.dart';
import '../../../core/storage/secure/secure_storage_keys.dart';
import '../../../core/storage/secure/secure_storage_service.dart';
import '../domain/authentication_repository.dart';
import '../domain/authenticated_user.dart';
import '../domain/login_credentials.dart';
import 'installation_identity.dart';
import 'login_request_dto.dart';
import 'login_response_dto.dart';

final class ApiAuthenticationRepository implements AuthenticationRepository {
  ApiAuthenticationRepository({
    required ApiClient apiClient,
    required SecureStorageService secureStorage,
    InstallationIdentity? installationIdentity,
  }) : _client = apiClient,
       _secureStorage = secureStorage,
       _installationIdentity =
           installationIdentity ?? InstallationIdentity(secureStorage);

  final ApiClient _client;
  final SecureStorageService _secureStorage;
  final InstallationIdentity _installationIdentity;

  @override
  Future<AuthenticatedUser> login(LoginCredentials credentials) async {
    final deviceId =
        credentials.deviceId ??
        (credentials.deviceName == 'mobile'
            ? await _installationIdentity.getOrCreateId()
            : null);
    final request = LoginRequestDto.fromCredentials(
      credentials,
      deviceId: deviceId,
    );

    final response = await _client.post<Object?>(
      '/login',
      data: request.toJson(),
    );
    final payload = _asMap(response.data);

    final LoginResponseDto loginResponse;
    try {
      loginResponse = LoginResponseDto.fromJson(payload);
    } on FormatException {
      throw const ParsingException(code: 'INVALID_LOGIN_RESPONSE');
    }

    final user = loginResponse.toDomain();
    if (!user.role.canAccessMobileWorkspace) {
      await _clearRejectedLocalAuthentication();
      var tokenRevoked = false;
      try {
        await _client.postWithTransientBearer<Object?>(
          '/logout',
          bearerToken: loginResponse.accessToken,
        );
        tokenRevoked = true;
      } on Object {
        // The user remains signed out locally if server revocation is down.
      }
      throw UnsupportedMobileWorkspaceException(
        serverRole: user.role.serverValue,
        serverTokenRevoked: tokenRevoked,
      );
    }

    await _secureStorage.write(
      key: SecureStorageKeys.accessToken,
      value: loginResponse.accessToken,
    );
    return user;
  }

  @override
  Future<void> logout() async {
    final token = await _secureStorage.read(key: SecureStorageKeys.accessToken);
    if (token == null || token.trim().isEmpty) return;

    try {
      await _client.post<Object?>('/logout');
    } on UnauthorizedException {
      // In logout context, 401 means Laravel no longer accepts this token.
      await _secureStorage.delete(key: SecureStorageKeys.accessToken);
      return;
    }
    await _secureStorage.delete(key: SecureStorageKeys.accessToken);
  }

  Map<String, Object?> _asMap(Object? value) {
    if (value is Map && value.keys.every((key) => key is String)) {
      return Map<String, Object?>.from(value);
    }
    throw const ParsingException(code: 'INVALID_LOGIN_RESPONSE');
  }

  Future<void> _clearRejectedLocalAuthentication() async {
    await _secureStorage.delete(key: SecureStorageKeys.accessToken);
    await _secureStorage.delete(key: SecureStorageKeys.localRole);
    await _secureStorage.delete(key: SecureStorageKeys.localUserId);
    await _secureStorage.delete(
      key: SecureStorageKeys.employeeSessionStartedAt,
    );
    await _secureStorage.delete(key: SecureStorageKeys.lastUserActivityAt);
  }
}
