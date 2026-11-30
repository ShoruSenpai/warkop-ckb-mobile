import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../domain/login_credentials.dart';
import 'login_controller.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;
  String? _validationMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit({bool replaceSession = false}) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _validationMessage = 'Isi email dan kata sandi.');
      return;
    }
    setState(() => _validationMessage = null);
    await ref
        .read(loginControllerProvider.notifier)
        .login(
          LoginCredentials(
            email: email,
            password: password,
            deviceName: kIsWeb ? 'web' : 'mobile',
            replaceSession: replaceSession ? true : null,
          ),
        );
    if (!mounted) return;
    final state = ref.read(loginControllerProvider);
    if (!replaceSession && state.hasActiveSessionConflict) {
      final shouldReplace = await _showActiveSessionConflictDialog();
      if (!mounted || shouldReplace != true) return;
      await _submit(replaceSession: true);
      return;
    }
    final rejectedRole = state.rejectedRole;
    if (rejectedRole != null) {
      await AppDialog.show(
        context: context,
        title: 'Workspace Belum Tersedia',
        message: rejectedRole == 'admin' || rejectedRole == 'owner'
            ? 'Halaman Admin dan Owner masih dalam tahap pembangunan. '
                  'Silakan gunakan akun dengan akses Employee atau Cashier '
                  'untuk sementara.'
            : 'Role akun ini belum dikenali oleh aplikasi.',
        actionLabel: 'Tutup',
        icon: FontAwesomeIcons.circleExclamation,
      );
    }
  }

  Future<bool?> _showActiveSessionConflictDialog() {
    return AppDialog.confirm(
      context: context,
      title: 'Akun Aktif di Perangkat Lain',
      message:
          'Akun ini sedang digunakan pada perangkat lain. Pilih Logout untuk '
          'menghapus sesi di perangkat lain agar dapat masuk di perangkat ini.',
      cancelLabel: 'Batal',
      confirmLabel: 'Logout',
      icon: FontAwesomeIcons.triangleExclamation,
      isDestructive: true,
      barrierDismissible: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final loginState = ref.watch(loginControllerProvider);
    final message = _validationMessage ?? loginState.errorMessage;

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LoginHeroHeader(),
            Transform.translate(
              offset: const Offset(0, -20),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.x4,
                      0,
                      AppSpacing.x4,
                      AppSpacing.x6,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(
                          color: AppColors.line,
                          width: 1.1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.brandBlueDeep.withValues(
                              alpha: 0.14,
                            ),
                            blurRadius: 28,
                            spreadRadius: 1,
                            offset: const Offset(0, 12),
                          ),
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: 0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(AppSpacing.x6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'MASUK AKUN',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x1),
                          Text(
                            'Selamat Datang',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x1),
                          Text(
                            'Masuk menggunakan email dan kata sandi akun Anda.',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppSpacing.x5),
                          Text(
                            'Email',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x2),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            textAlignVertical: TextAlignVertical.center,
                            decoration: _fieldDecoration(
                              context,
                              labelText: 'Email',
                              hintText: 'nama@cakkebo.id',
                              prefixIcon: FontAwesomeIcons.envelope,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x4),
                          Text(
                            'Kata sandi',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x2),
                          TextField(
                            controller: _passwordController,
                            obscureText: !_showPassword,
                            textInputAction: TextInputAction.done,
                            textAlignVertical: TextAlignVertical.center,
                            onSubmitted: (_) => _submit(),
                            decoration: _fieldDecoration(
                              context,
                              labelText: 'Kata sandi',
                              hintText: 'Masukkan kata sandi',
                              prefixIcon: FontAwesomeIcons.lock,
                              suffixIcon: SizedBox(
                                width: 44,
                                height: 44,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  tooltip: _showPassword
                                      ? 'Sembunyikan kata sandi'
                                      : 'Tampilkan kata sandi',
                                  onPressed: () => setState(
                                    () => _showPassword = !_showPassword,
                                  ),
                                  icon: Center(
                                    child: FaIcon(
                                      _showPassword
                                          ? FontAwesomeIcons.eyeSlash
                                          : FontAwesomeIcons.eye,
                                      size: 16,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (message != null) ...[
                            const SizedBox(height: AppSpacing.x4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.x3,
                                vertical: AppSpacing.x2 + 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.error.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.control,
                                ),
                                border: Border.all(
                                  color: colors.error.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                message,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.x6),
                          FilledButton(
                            onPressed: loginState.isSubmitting ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.brandBlue,
                              foregroundColor: colors.onPrimary,
                              minimumSize: const Size.fromHeight(50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (loginState.isSubmitting) ...[
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.onPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.x2),
                                ],
                                Text(
                                  loginState.isSubmitting
                                      ? 'Memproses…'
                                      : 'Masuk',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colors.onPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (!loginState.isSubmitting) ...[
                                  const SizedBox(width: AppSpacing.x2),
                                  const FaIcon(
                                    FontAwesomeIcons.arrowRight,
                                    size: 14,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String labelText,
    required String hintText,
    required FaIconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      isDense: true,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x3 + 2,
      ),
      prefixIcon: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: FaIcon(prefixIcon, size: 16, color: colors.onSurfaceVariant),
        ),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
    );
  }
}

class _LoginHeroHeader extends StatelessWidget {
  const _LoginHeroHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(AppRadius.feature),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.brandBlue, AppColors.brandBlueDeep],
                ),
              ),
            ),
          ),
          Positioned(
            left: -46,
            top: -54,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onPrimary.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            right: -32,
            bottom: -44,
            child: Container(
              width: 164,
              height: 164,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onPrimary.withValues(alpha: 0.06),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.x6,
                topInset + AppSpacing.x6,
                AppSpacing.x6,
                AppSpacing.x10 + AppSpacing.x6,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ink.withValues(alpha: 0.16),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: FaIcon(
                        FontAwesomeIcons.mugHot,
                        size: 30,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x4),
                  Text(
                    'Warkop Cak Kebo',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: colors.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.x1),
                  Text(
                    'Portal Karyawan & Kasir',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onPrimary.withValues(alpha: 0.88),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
