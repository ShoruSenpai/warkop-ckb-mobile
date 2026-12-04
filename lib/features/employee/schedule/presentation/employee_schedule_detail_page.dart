import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../shared/icons/app_icons.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_loading.dart';
import '../../data/employee_read_models.dart';
import '../../data/employee_read_repository.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_read_providers.dart';

class EmployeeScheduleDetailPage extends ConsumerWidget {
  const EmployeeScheduleDetailPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId = ref.watch(employeeReadOwnerProvider);
    final scheduleId = int.tryParse(
      GoRouterState.of(context).pathParameters['scheduleId'] ?? '',
    );
    if (ownerId == null || scheduleId == null) {
      return const AppErrorView(
        message: 'Detail jadwal belum dapat dibuka. Kembali dan coba lagi.',
      );
    }

    final schedule = ref.watch(
      employeeScheduleDetailReadProvider((
        ownerId: ownerId,
        scheduleId: scheduleId,
      )),
    );

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.x4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Kembali',
                onPressed: () => context.pop(),
                icon: const FaIcon(AppIcons.back, size: 18),
              ),
              Expanded(
                child: Text(
                  'Detail jadwal',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
          child: schedule.hasError && !schedule.isLoading
              ? AppErrorView(
                  message: _safeMessage(schedule.error ?? Exception()),
                  onRetry: () => ref.invalidate(
                    employeeScheduleDetailReadProvider((
                      ownerId: ownerId,
                      scheduleId: scheduleId,
                    )),
                  ),
                )
              : schedule.value != null
              ? _ScheduleDetails(result: schedule.value!)
              : const AppLoading(label: 'Memuat detail jadwal'),
        ),
      ],
    );
  }
}

class _ScheduleDetails extends StatelessWidget {
  const _ScheduleDetails({required this.result});

  final EmployeeReadResult<Map<String, Object?>> result;

  @override
  Widget build(BuildContext context) {
    final schedule = EmployeeScheduleReadModel.fromResource(result.data);
    if (result.data.isEmpty) {
      return const AppEmptyState(
        title: 'Detail jadwal tidak tersedia',
        message: 'Server belum mengirim detail untuk jadwal ini.',
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (result.isOffline) ...[
              EmployeeCachedDataNotice(cachedAt: result.cachedAt),
              const SizedBox(height: AppSpacing.x4),
            ],
            Text(
              schedule.shiftName ?? 'Jadwal kerja',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.x4),
            _DetailValue(
              label: 'Tanggal',
              value: _value(schedule.scheduleDate),
            ),
            _DetailValue(label: 'Mulai', value: _time(schedule.startTime)),
            _DetailValue(label: 'Selesai', value: _time(schedule.endTime)),
          ],
        ),
      ),
    );
  }
}

class _DetailValue extends StatelessWidget {
  const _DetailValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.x2),
    child: Row(
      children: [
        SizedBox(width: 96, child: Text(label)),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

String _value(Object? value, {String fallback = '-'}) =>
    value is String && value.trim().isNotEmpty ? value.trim() : fallback;

String _time(Object? value) {
  if (value is! String || value.trim().isEmpty) return '-';
  final time = value.contains('T') ? value.split('T').last : value;
  return time.length >= 5 ? time.substring(0, 5) : time;
}

String _safeMessage(Object error) => error is AppException
    ? error.userMessage
    : 'Detail jadwal belum dapat dimuat.';
