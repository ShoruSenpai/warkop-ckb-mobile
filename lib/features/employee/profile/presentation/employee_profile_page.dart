import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../app/responsive/device_classification.dart';
import '../../../../app/responsive/responsive_builder.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/providers/network_providers.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../../auth/presentation/login_controller.dart';
import '../../data/employee_read_repository.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_design_components.dart';
import '../../presentation/employee_pull_to_refresh.dart';
import '../../presentation/employee_read_providers.dart';
import '../data/employee_profile_view_data.dart';

class EmployeeProfilePage extends ConsumerWidget {
  const EmployeeProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId = ref.watch(employeeReadOwnerProvider);
    if (ownerId == null) {
      return const AppErrorView(
        message: 'Sesi tidak tersedia. Masuk kembali untuk membuka data.',
      );
    }
    final profile = ref.watch(employeeProfileReadProvider(ownerId));
    final profileData = profile.value == null
        ? null
        : EmployeeProfileViewData.fromResource(profile.value!.data);

    return EmployeePullToRefresh(
      onRefresh: () => _refreshProfile(ref, ownerId),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmployeeHeaderBody(
            header: EmployeePageHeading(
              title: profileData?.fullName ?? 'Profile',
              centered: true,
              leading: EmployeeAvatar(
                name: profileData?.fullName,
                radius: 38,
                inverse: true,
              ),
              pill: const EmployeeHeaderPill(
                icon: FontAwesomeIcons.idCard,
                label: 'Data pegawai dan akun',
              ),
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (profile.hasError && !profile.isLoading)
                  AppErrorView(
                    message: _safeMessage(profile.error ?? Exception()),
                    onRetry: () =>
                        ref.invalidate(employeeProfileReadProvider(ownerId)),
                  )
                else if (profile.value != null)
                  _profileContent(context, profile.value!)
                else
                  const LinearProgressIndicator(),
                const SizedBox(height: AppSpacing.x5),
                const _ProfileLogoutSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileLogoutSection extends ConsumerWidget {
  const _ProfileLogoutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final loginState = ref.watch(loginControllerProvider);
    final connectivity = ref
        .watch(networkConnectivityStatusProvider)
        .asData
        ?.value;
    final isOffline = connectivity != null && !connectivity.hasNetworkInterface;

    return EmployeeSectionCard(
      title: 'Sesi akun',
      icon: FontAwesomeIcons.rightFromBracket,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isOffline) ...[
            Text(
              'Logout hanya dapat dilakukan saat terhubung ke internet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.x3),
          ],
          OutlinedButton.icon(
            onPressed: loginState.isSubmitting || isOffline
                ? null
                : () => _confirmAndLogout(context, ref),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              side: BorderSide(
                color: isOffline
                    ? colors.outline
                    : colors.error.withValues(alpha: 0.45),
              ),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: loginState.isSubmitting
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.error,
                    ),
                  )
                : const FaIcon(FontAwesomeIcons.rightFromBracket, size: 16),
            label: Text(
              loginState.isSubmitting ? 'Memproses…' : 'Keluar',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Keluar dari akun?',
      message:
          'Token sesi pada perangkat ini akan dihapus. Data cache lokal tetap '
          'tersimpan. Pastikan perangkat terhubung ke internet.',
      cancelLabel: 'Batal',
      confirmLabel: 'Keluar',
      icon: FontAwesomeIcons.rightFromBracket,
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    final loggedOut = await ref.read(loginControllerProvider.notifier).logout();
    if (!context.mounted) return;
    if (!loggedOut) {
      final errorMessage = ref.read(loginControllerProvider).errorMessage;
      if (errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      }
    }
  }
}

Widget _profileContent(
  BuildContext context,
  EmployeeReadResult<Map<String, Object?>> result,
) {
  final data = EmployeeProfileViewData.fromResource(result.data);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (result.isOffline) ...[
        EmployeeCachedDataNotice(cachedAt: result.cachedAt),
        const SizedBox(height: AppSpacing.x4),
      ],
      ResponsiveBuilder(
        builder: (context, windowClass) {
          final employee = _ProfileGroup(
            title: 'Data karyawan',
            icon: FontAwesomeIcons.idBadge,
            values: {
              'ID karyawan': data.employeeCode,
              'Jabatan': data.position,
              'Nomor telepon': data.phoneNumber,
            },
          );
          final account = _ProfileGroup(
            title: 'Data akun',
            icon: FontAwesomeIcons.userShield,
            values: {
              'Username': data.username,
              'Email': data.email,
              'Role akun': data.accountRole,
            },
          );
          if (windowClass == WindowClass.expanded) {
            return Row(
              key: const ValueKey('employee-profile-wide-groups'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: employee),
                const SizedBox(width: AppSpacing.x4),
                Expanded(child: account),
              ],
            );
          }
          return Column(
            children: [
              employee,
              const SizedBox(height: AppSpacing.x4),
              account,
            ],
          );
        },
      ),
    ],
  );
}

class _ProfileGroup extends StatelessWidget {
  const _ProfileGroup({
    required this.title,
    required this.icon,
    required this.values,
  });

  final String title;
  final FaIconData icon;
  final Map<String, String?> values;

  @override
  Widget build(BuildContext context) {
    final entries = values.entries.toList(growable: false);
    return EmployeeSectionCard(
      title: title,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) ...[
              const SizedBox(height: AppSpacing.x3),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.x3),
            ],
            EmployeeInfoField(
              label: entries[index].key,
              value: entries[index].value ?? 'Belum tersedia',
            ),
          ],
        ],
      ),
    );
  }
}

String _safeMessage(Object error) => error is AppException
    ? error.userMessage
    : 'Data profil belum dapat dimuat.';

Future<void> _refreshProfile(WidgetRef ref, String ownerId) async {
  final refreshedProfile = ref.refresh(
    employeeProfileReadProvider(ownerId).future,
  );
  try {
    await refreshedProfile;
  } on Object {
    // The provider retains the request error for its existing error state.
  }
}
