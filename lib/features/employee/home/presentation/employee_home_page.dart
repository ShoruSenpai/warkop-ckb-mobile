import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/responsive/device_classification.dart';
import '../../../../app/responsive/responsive_builder.dart';
import '../../../../app/responsive/responsive_container.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../data/employee_read_repository.dart';
import '../../data/employee_read_models.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_read_providers.dart';
import '../../profile/data/employee_profile_view_data.dart';

class EmployeeHomePage extends ConsumerWidget {
  const EmployeeHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId = ref.watch(employeeReadOwnerProvider);
    if (ownerId == null) {
      return const AppErrorView(
        message: 'Sesi tidak tersedia. Masuk kembali untuk membuka data.',
      );
    }

    final profile = ref.watch(employeeProfileReadProvider(ownerId));
    final schedules = ref.watch(employeeTodayScheduleReadProvider(ownerId));
    final attendances = ref.watch(employeeTodayAttendanceReadProvider(ownerId));

    return ListView(
      children: [
        ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HomeHeading(
                state: profile,
                onRetry: () =>
                    ref.invalidate(employeeProfileReadProvider(ownerId)),
              ),
              const SizedBox(height: AppSpacing.x6),
              ResponsiveBuilder(
                builder: (context, windowClass) {
                  final schedulePanel = _ReadPanel<List<Map<String, Object?>>>(
                    title: 'Jadwal hari ini',
                    state: schedules,
                    onRetry: () => ref.invalidate(
                      employeeTodayScheduleReadProvider(ownerId),
                    ),
                    emptyTitle: 'Belum ada jadwal',
                    emptyMessage: 'Jadwal kerja hari ini belum tersedia.',
                    content: (items) => _ScheduleContent(items: items),
                  );
                  final attendancePanel =
                      _ReadPanel<List<Map<String, Object?>>>(
                        title: 'Presensi hari ini',
                        state: attendances,
                        onRetry: () => ref.invalidate(
                          employeeTodayAttendanceReadProvider(ownerId),
                        ),
                        emptyTitle: 'Belum ada catatan presensi',
                        emptyMessage:
                            'Catatan presensi hari ini belum tersedia.',
                        content: (items) => _AttendanceContent(items: items),
                      );

                  if (windowClass == WindowClass.expanded) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: schedulePanel),
                        const SizedBox(width: AppSpacing.x4),
                        Expanded(child: attendancePanel),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      schedulePanel,
                      const SizedBox(height: AppSpacing.x4),
                      attendancePanel,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeHeading extends StatelessWidget {
  const _HomeHeading({required this.state, required this.onRetry});

  final AsyncValue<EmployeeReadResult<Map<String, Object?>>> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final result = state.value;
    if (result != null) {
      final profile = EmployeeProfileViewData.fromResource(result.data);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HomeTitle(name: profile.fullName),
          if (result.isOffline) ...[
            const SizedBox(height: AppSpacing.x3),
            EmployeeCachedDataNotice(cachedAt: result.cachedAt),
          ],
        ],
      );
    }
    if (state.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _HomeTitle(name: null),
          const SizedBox(height: AppSpacing.x2),
          AppErrorView(
            message: _safeMessage(state.error ?? Exception()),
            onRetry: onRetry,
          ),
        ],
      );
    }
    return const _HomeTitle(name: null);
  }
}

class _HomeTitle extends StatelessWidget {
  const _HomeTitle({required this.name});

  final String? name;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Beranda', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: AppSpacing.x1),
      Text(
        name == null ? 'Ringkasan karyawan' : 'Selamat datang, $name',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ],
  );
}

class _ReadPanel<T> extends StatelessWidget {
  const _ReadPanel({
    required this.title,
    required this.state,
    required this.onRetry,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.content,
  });

  final String title;
  final AsyncValue<EmployeeReadResult<T>> state;
  final VoidCallback onRetry;
  final String emptyTitle;
  final String emptyMessage;
  final Widget Function(T data) content;

  @override
  Widget build(BuildContext context) {
    final result = state.value;
    final body = result != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (result.isOffline) ...[
                EmployeeCachedDataNotice(cachedAt: result.cachedAt),
                const SizedBox(height: AppSpacing.x3),
              ],
              _isEmpty(result.data)
                  ? AppEmptyState(title: emptyTitle, message: emptyMessage)
                  : content(result.data),
            ],
          )
        : state.hasError
        ? AppErrorView(
            message: _safeMessage(state.error ?? Exception()),
            onRetry: onRetry,
          )
        : const LinearProgressIndicator();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.x4),
            body,
          ],
        ),
      ),
    );
  }

  bool _isEmpty(T data) => data is List && data.isEmpty;
}

class _ScheduleContent extends StatelessWidget {
  const _ScheduleContent({required this.items});

  final List<Map<String, Object?>> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final item in items) ...[
        if (item != items.first) const Divider(height: AppSpacing.x6),
        _ScheduleRow(item: EmployeeScheduleReadModel.fromResource(item)),
      ],
    ],
  );
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.item});

  final EmployeeScheduleReadModel item;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: AppSpacing.x1),
        child: FaIcon(FontAwesomeIcons.clock, size: 16),
      ),
      const SizedBox(width: AppSpacing.x3),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.shiftName ?? 'Jadwal kerja',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.x1),
            Text(
              '${_date(item.scheduleDate)} | '
              '${_time(item.startTime)}-${_time(item.endTime)}',
            ),
            _ScheduleDetailButton(scheduleId: item.id),
          ],
        ),
      ),
    ],
  );
}

class _ScheduleDetailButton extends StatelessWidget {
  const _ScheduleDetailButton({required this.scheduleId});

  final int? scheduleId;

  @override
  Widget build(BuildContext context) {
    if (scheduleId == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.x2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => context.push('/employee/schedules/$scheduleId'),
          icon: const FaIcon(FontAwesomeIcons.arrowUpRightFromSquare),
          label: const Text('Lihat detail jadwal'),
        ),
      ),
    );
  }
}

class _AttendanceContent extends StatelessWidget {
  const _AttendanceContent({required this.items});

  final List<Map<String, Object?>> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final item in items) ...[
        if (item != items.first) const Divider(height: AppSpacing.x6),
        _AttendanceSummary(
          item: EmployeeAttendanceReadModel.fromResource(item),
        ),
      ],
    ],
  );
}

class _ReadValue extends StatelessWidget {
  const _ReadValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.x1),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 88,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.x2),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({required this.item});

  final EmployeeAttendanceReadModel item;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _ReadValue(label: 'Tanggal', value: _date(item.attendanceDate)),
      _ReadValue(label: 'Status', value: item.status ?? '-'),
      _ReadValue(label: 'Masuk', value: _time(item.clockIn)),
      _ReadValue(label: 'Pulang', value: _time(item.clockOut)),
    ],
  );
}

String _date(Object? value) {
  if (value is! String) return '-';
  final parts = value.split('-');
  if (parts.length != 3 || parts.any((part) => part.isEmpty)) return value;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}

String _time(Object? value) {
  if (value is! String || value.trim().isEmpty) return '-';
  final timePart = value.contains('T') ? value.split('T').last : value;
  return timePart.length >= 5 ? timePart.substring(0, 5) : timePart;
}

String _safeMessage(Object error) =>
    error is AppException ? error.userMessage : 'Data belum dapat dimuat.';
