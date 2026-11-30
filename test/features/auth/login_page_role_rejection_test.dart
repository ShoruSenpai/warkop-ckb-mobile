import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/session/session_manager.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/features/auth/data/authentication_providers.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/account_role.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authentication_repository.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/authenticated_user.dart';
import 'package:warkop_ckb_mobile/features/auth/domain/login_credentials.dart';
import 'package:warkop_ckb_mobile/features/auth/presentation/login_page.dart';

void main() {
  for (final role in ['admin', 'owner']) {
    testWidgets(
      '$role sees the unavailable workspace dialog and stays at login',
      (tester) async {
        await _submitLogin(tester, role);

        expect(find.text('Workspace Belum Tersedia'), findsOneWidget);
        expect(
          find.text(
            'Halaman Admin dan Owner masih dalam tahap pembangunan. Silakan '
            'gunakan akun dengan akses Employee atau Cashier untuk sementara.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();

        expect(find.byType(LoginPage), findsOneWidget);
        expect(find.text('Masuk'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('unknown role is rejected and remains on login', (tester) async {
    await _submitLogin(tester, 'auditor');

    expect(find.text('Workspace Belum Tersedia'), findsOneWidget);
    expect(
      find.text('Role akun ini belum dikenali oleh aplikasi.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _submitLogin(WidgetTester tester, String role) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authenticationRepositoryProvider.overrideWithValue(
          _AuthenticationRepository(role),
        ),
        sessionManagerProvider.overrideWith(_UnauthenticatedSessionManager.new),
      ],
      child: const MaterialApp(home: LoginPage()),
    ),
  );
  await tester.enterText(
    find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Email',
    ),
    'account@example.test',
  );
  await tester.enterText(
    find.byWidgetPredicate(
      (widget) => widget is TextField && widget.obscureText,
    ),
    'test-only-password',
  );
  final submitBtn = find.widgetWithText(FilledButton, 'Masuk');
  await tester.ensureVisible(submitBtn);
  await tester.pumpAndSettle();
  await tester.tap(submitBtn);
  await tester.pumpAndSettle();
}

final class _AuthenticationRepository implements AuthenticationRepository {
  _AuthenticationRepository(this.role);

  final String role;

  @override
  Future<AuthenticatedUser> login(LoginCredentials credentials) async =>
      AuthenticatedUser(
        id: 'user-9',
        username: 'account',
        email: credentials.email,
        role: AccountRole.fromServerValue(role),
      );

  @override
  Future<void> logout() async {}
}

final class _UnauthenticatedSessionManager extends SessionManager {
  @override
  Future<SessionState> build() async =>
      SessionState(status: SessionStatus.unauthenticated);
}
