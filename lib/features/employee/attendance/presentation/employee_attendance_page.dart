import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../app/responsive/responsive_container.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../data/employee_api.dart';
import '../../data/employee_read_models.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_read_providers.dart';

class EmployeeAttendancePage extends ConsumerWidget {
  const EmployeeAttendancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId = ref.watch(employeeReadOwnerProvider);
    if (ownerId == null) {
      return const AppErrorView(
        message: 'Sesi tidak tersedia. Masuk kembali untuk membuka data.',
      );
    }

    final today = ref.watch(employeeTodayAttendanceReadProvider(ownerId));
    final history = ref.watch(employeeAttendanceHistoryReadProvider(ownerId));
    final result = history.value;

    return ListView(
      children: [
        ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Presensi',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.x2),
              Text(
                'Catatan terbaru dari server. Halaman ini hanya menampilkan data.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.x4),
              OutlinedButton.icon(
                onPressed: null,
                icon: const FaIcon(FontAwesomeIcons.clock),
                label: const Text('Mulai Presensi Hari Ini'),
              ),
              const SizedBox(height: AppSpacing.x2),
              Text(
                'Proses check-in akan tersedia pada tahap berikutnya.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.x4),
              Text(
                'Status hari ini',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.x2),
              if (today.value case final todayResult?) ...[
                if (todayResult.isOffline) ...[
                  EmployeeCachedDataNotice(cachedAt: todayResult.cachedAt),
                  const SizedBox(height: AppSpacing.x2),
                ],
                if (todayResult.data.isEmpty)
                  const AppEmptyState(
                    title: 'Status belum tersedia',
                    message: 'Server belum mengirim catatan presensi untuk hari ini.',
                  )
                else
                  _HistoryList(
                    page: EmployeeApiPage(
                      data: todayResult.data,
                      links: const {},
                      meta: const {},
                    ),
                  ),
              ] else if (today.hasError) ...[
                AppErrorView(
                  message: _safeMessage(today.error ?? Exception()),
                  onRetry: () => ref.invalidate(
                    employeeTodayAttendanceReadProvider(ownerId),
                  ),
                ),
              ] else ...[
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: AppSpacing.x6),
              Text(
                'Riwayat presensi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.x2),
              if (result != null) ...[
                if (result.isOffline) ...[
                  EmployeeCachedDataNotice(cachedAt: result.cachedAt),
                  const SizedBox(height: AppSpacing.x4),
                ],
                _HistoryList(page: result.data),
              ] else if (history.hasError) ...[
                AppErrorView(
                  message: _safeMessage(history.error ?? Exception()),
                  onRetry: () => ref.invalidate(
                    employeeAttendanceHistoryReadProvider(ownerId),
                  ),
                ),
              ] else ...[
                const LinearProgressIndicator(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.page});

  final EmployeeApiPage page;

  @override
  Widget build(BuildContext context) {
    if (page.data.isEmpty) {
      return const AppEmptyState(
        title: 'Belum ada riwayat presensi',
        message: 'Riwayat akan muncul setelah tersedia dari server.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in page.data) ...[
          if (item != page.data.first) const SizedBox(height: AppSpacing.x3),
          _AttendanceRecord(
            item: EmployeeAttendanceReadModel.fromResource(item),
          ),
        ],
      ],
    );
  }
}

class _AttendanceRecord extends StatelessWidget {
  const _AttendanceRecord({required this.item});

  final EmployeeAttendanceReadModel item;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const FaIcon(FontAwesomeIcons.calendarCheck, size: 18),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: Text(
                  _formatDate(item.attendanceDate),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(item.status ?? '-'),
            ],
          ),
          const SizedBox(height: AppSpacing.x3),
          Wrap(
            spacing: AppSpacing.x6,
            runSpacing: AppSpacing.x2,
            children: [
              _ClockValue(label: 'Masuk', value: _formatTime(item.clockIn)),
              _ClockValue(label: 'Pulang', value: _formatTime(item.clockOut)),
              _ClockValue(label: 'Jenis', value: item.attendanceType ?? '-'),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ClockValue extends StatelessWidget {
  const _ClockValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: AppSpacing.x1),
      Text(value),
    ],
  );
}

String _formatDate(Object? value) {
  if (value is! String) return 'Tanggal tidak tersedia';
  final parts = value.split('-');
  if (parts.length != 3 || parts[0].length != 4) {
    return 'Tanggal tidak tersedia';
  }
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}

String _formatTime(Object? value) {
  if (value is! String || value.trim().isEmpty) return '-';
  final time = value.contains('T') ? value.split('T').last : value;
  return time.length >= 5 ? time.substring(0, 5) : '-';
}

String _safeMessage(Object error) => error is AppException
    ? error.userMessage
    : 'Riwayat presensi belum dapat dimuat.';
