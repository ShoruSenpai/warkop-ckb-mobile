import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/providers/network_providers.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/session/session_state.dart';
import '../data/authentication_providers.dart';
import '../domain/authenticated_user.dart';
import '../domain/login_credentials.dart';

final loginControllerProvider = NotifierProvider<LoginController, LoginState>(
  LoginController.new,
);

enum LoginStatus {
  idle,
  submitting,
  failed,
  activeSessionConflict,
  workspaceUnavailable,
}

final class LoginState {
  const LoginState({
    this.status = LoginStatus.idle,
    this.errorMessage,
    this.rejectedRole,
    this.serverTokenRevoked,
  });

  final LoginStatus status;
  final String? errorMessage;
  final String? rejectedRole;
  final bool? serverTokenRevoked;

  bool get isSubmitting => status == LoginStatus.submitting;
  bool get hasActiveSessionConflict =>
      status == LoginStatus.activeSessionConflict;
}

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  Future<AuthenticatedUser?> login(LoginCredentials credentials) async {
    if (state.isSubmitting) return null;
    state = const LoginState(status: LoginStatus.submitting);

    try {
      final user = await ref
          .read(authenticationRepositoryProvider)
          .login(credentials);
      if (!user.role.canAccessMobileWorkspace) {
        var tokenRevoked = false;
        try {
          await ref.read(authenticationRepositoryProvider).logout();
          tokenRevoked = true;
        } on Object {
          // Defense in depth for non-API repository implementations.
        }
        await _clearRejectedInMemorySession();
        state = LoginState(
          status: LoginStatus.workspaceUnavailable,
          rejectedRole: user.role.serverValue,
          serverTokenRevoked: tokenRevoked,
        );
        return null;
      }
      await ref
          .read(sessionManagerProvider.notifier)
          .establishAfterLogin(
            serverUserId: user.id,
            serverRole: user.role.serverValue,
          );
      state = const LoginState();
      return user;
    } on UnsupportedMobileWorkspaceException catch (error) {
      await _clearRejectedInMemorySession();
      state = LoginState(
        status: LoginStatus.workspaceUnavailable,
        rejectedRole: error.serverRole,
        serverTokenRevoked: error.serverTokenRevoked,
      );
      return null;
    } on ConflictException catch (error) {
      state = LoginState(
        status: error.code == 'ACTIVE_SESSION_EXISTS'
            ? LoginStatus.activeSessionConflict
            : LoginStatus.failed,
        errorMessage: _safeErrorMessage(error, isLogout: false),
      );
      return null;
    } on ApiException catch (error) {
      state = LoginState(
        status:
            error.statusCode == 409 && error.code == 'ACTIVE_SESSION_EXISTS'
            ? LoginStatus.activeSessionConflict
            : LoginStatus.failed,
        errorMessage: _safeErrorMessage(error, isLogout: false),
      );
      return null;
    } on Object catch (error) {
      state = LoginState(
        status: LoginStatus.failed,
        errorMessage: _safeErrorMessage(error, isLogout: false),
      );
      return null;
    }
  }

  Future<bool> logout() async {
    if (state.isSubmitting) return false;
    final connectivity = ref
        .read(networkConnectivityStatusProvider)
        .asData
        ?.value;
    if (connectivity != null && !connectivity.hasNetworkInterface) {
      state = const LoginState(
        status: LoginStatus.failed,
        errorMessage:
            'Logout hanya dapat dilakukan saat terhubung ke internet.',
      );
      return false;
    }

    state = const LoginState(status: LoginStatus.submitting);

    try {
      await ref.read(authenticationRepositoryProvider).logout();
      await ref
          .read(sessionManagerProvider.notifier)
          .markUnauthenticatedAfterLogout();
      state = const LoginState();
      return true;
    } on Object catch (error) {
      state = LoginState(
        status: LoginStatus.failed,
        errorMessage: _safeErrorMessage(error, isLogout: true),
      );
      return false;
    }
  }

  String _safeErrorMessage(Object error, {required bool isLogout}) {
    if (!isLogout && error is UnauthorizedException) {
      return 'Email atau kata sandi tidak sesuai.';
    }
    if (error is AppException) return error.userMessage;
    return isLogout
        ? 'Logout tidak dapat dikonfirmasi. Coba lagi.'
        : 'Login tidak dapat diproses. Coba lagi.';
  }

  Future<void> _clearRejectedInMemorySession() async {
    if (ref.read(sessionManagerProvider).value?.status ==
        SessionStatus.authenticated) {
      await ref
          .read(sessionManagerProvider.notifier)
          .markUnauthenticatedAfterLogout();
    }
  }
}
