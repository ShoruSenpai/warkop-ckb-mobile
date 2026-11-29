import 'authenticated_user.dart';
import 'login_credentials.dart';

abstract interface class AuthenticationRepository {
  /// Authenticates with Laravel and returns its account identity.
  ///
  /// Implementations own token storage and must never expose credentials in
  /// logs. The returned user does not include the access token.
  Future<AuthenticatedUser> login(LoginCredentials credentials);

  /// Ends the current account session according to the repository policy.
  Future<void> logout();
}
