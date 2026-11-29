import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/responsive/responsive_container.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../data/employee_read_repository.dart';
import '../../presentation/employee_cached_data_notice.dart';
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

    return ListView(
      children: [
        ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Profile',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.x4),
              if (profile.value case final result?)
                _profileContent(context, result)
              else if (profile.hasError)
                AppErrorView(
                  message: _safeMessage(profile.error ?? Exception()),
                  onRetry: () =>
                      ref.invalidate(employeeProfileReadProvider(ownerId)),
                )
              else
                const LinearProgressIndicator(),
            ],
          ),
        ),
      ],
    );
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
      _ProfileGroup(
        title: 'Data karyawan',
        values: {
          'Nama lengkap': data.fullName,
          'ID karyawan': data.employeeCode,
          'Jabatan': data.position,
          'Nomor telepon': data.phoneNumber,
        },
      ),
      const SizedBox(height: AppSpacing.x4),
      _ProfileGroup(
        title: 'Data akun',
        values: {
          'Username': data.username,
          'Email': data.email,
          'Role akun': data.accountRole,
        },
      ),
    ],
  );
}

class _ProfileGroup extends StatelessWidget {
  const _ProfileGroup({required this.title, required this.values});

  final String title;
  final Map<String, String?> values;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.x3),
          for (final entry in values.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.x2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.key,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x1),
                  Text(entry.value ?? 'Belum tersedia'),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

String _safeMessage(Object error) => error is AppException
    ? error.userMessage
    : 'Data profil belum dapat dimuat.';
