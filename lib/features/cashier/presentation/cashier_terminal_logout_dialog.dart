import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/session/session_manager.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../data/cashier_models.dart';
import 'cashier_providers.dart';

Future<bool> showCashierTerminalLogoutDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const CashierTerminalLogoutDialog(),
  );
  return result == true;
}

class CashierTerminalLogoutDialog extends ConsumerStatefulWidget {
  const CashierTerminalLogoutDialog({super.key});

  @override
  ConsumerState<CashierTerminalLogoutDialog> createState() =>
      _CashierTerminalLogoutDialogState();
}

class _CashierTerminalLogoutDialogState
    extends ConsumerState<CashierTerminalLogoutDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.clear();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _cancel() {
    _passwordController.clear();
    Navigator.of(context).pop(false);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(
        () => _errorMessage = 'Email dan password Owner/Admin wajib diisi.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(cashierApiProvider)
          .terminalLogout(email: email, password: password);
      _passwordController.clear();
      await ref
          .read(sessionManagerProvider.notifier)
          .markUnauthenticatedAfterLogout();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on CashierRateLimitException catch (error) {
      _passwordController.clear();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.userMessage;
      });
    } on ValidationException catch (error) {
      _passwordController.clear();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.code == 'INVALID_SUPERVISOR_CREDENTIALS'
            ? 'Email atau password Owner/Admin tidak valid.'
            : error.userMessage;
      });
    } on ConflictException catch (error) {
      _passwordController.clear();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.code == 'ACTIVE_SHIFT_EXISTS'
            ? 'Masih terdapat shift kasir yang aktif. Tutup shift terlebih dahulu sebelum logout terminal.'
            : error.userMessage;
      });
    } on NetworkException {
      _passwordController.clear();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage =
            'Koneksi internet diperlukan untuk verifikasi logout terminal.';
      });
    } on TimeoutException {
      _passwordController.clear();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Koneksi ke server melewati batas waktu.';
      });
    } on AppException catch (error) {
      _passwordController.clear();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.userMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: FaIcon(
                        AppIcons.shieldHalved,
                        size: 18,
                        color: colors.error,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                  Expanded(
                    child: Text(
                      'Logout Terminal Kasir',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.x3),
              Text(
                'Tindakan ini akan mengeluarkan perangkat kasir dari sesi aktif. '
                'Masukkan kredensial akun Owner atau Admin untuk verifikasi.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.x3),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.x3),
              ],
              TextField(
                controller: _emailController,
                enabled: !_submitting,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Email Owner / Admin',
                ),
              ),
              const SizedBox(height: AppSpacing.x3),
              TextField(
                controller: _passwordController,
                enabled: !_submitting,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                    icon: FaIcon(
                      _obscurePassword
                          ? AppIcons.imagePreview
                          : AppIcons.warning,
                      size: 15,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting ? null : _cancel,
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submitting
                          ? null
                          : () => unawaited(_submit()),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.error,
                        foregroundColor: colors.onError,
                      ),
                      child: _submitting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onError,
                              ),
                            )
                          : const Text('Verifikasi & Logout'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
