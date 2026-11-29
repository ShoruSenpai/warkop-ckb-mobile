import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/app_loading.dart';
import '../../shared/widgets/app_button.dart';
import '../../features/auth/presentation/login_controller.dart';
import 'route_guard.dart';

class SessionLoadingPage extends StatelessWidget {
  const SessionLoadingPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: AppLoading(label: 'Memeriksa sesi')),
  );
}

class SessionUnavailablePage extends StatelessWidget {
  const SessionUnavailablePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FaIcon(FontAwesomeIcons.cloudArrowDown, size: 40),
                const SizedBox(height: 16),
                Text(
                  'Sesi belum dapat diperiksa',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Hubungkan aplikasi ke server atau masuk kembali untuk melanjutkan.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                AppButton(
                  label: 'Ke halaman masuk',
                  onPressed: () => context.go(loginLocation),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class UnsupportedAccessPage extends ConsumerWidget {
  const UnsupportedAccessPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loginState = ref.watch(loginControllerProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FaIcon(FontAwesomeIcons.ban, size: 40),
                const SizedBox(height: 16),
                Text(
                  'Akses belum tersedia',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Role akun ini belum didukung oleh aplikasi.',
                  textAlign: TextAlign.center,
                ),
                if (loginState.errorMessage case final message?) ...[
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 20),
                AppButton(
                  label: loginState.isSubmitting ? 'Memproses…' : 'Keluar',
                  onPressed: loginState.isSubmitting
                      ? null
                      : () async {
                          final loggedOut = await ref
                              .read(loginControllerProvider.notifier)
                              .logout();
                          if (loggedOut && context.mounted) {
                            context.go(loginLocation);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
