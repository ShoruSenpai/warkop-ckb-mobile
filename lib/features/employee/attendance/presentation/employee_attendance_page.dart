import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/responsive/device_classification.dart';
import '../../../../app/responsive/responsive_builder.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/providers/network_providers.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/session/session_state.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../data/employee_api.dart';
import '../../data/employee_read_models.dart';
import '../../data/employee_read_repository.dart';
import '../../data/employee_schedule_availability.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_design_components.dart';
import '../../presentation/employee_pull_to_refresh.dart';
import '../../presentation/employee_read_providers.dart';
import '../../presentation/employee_schedule_status_card.dart';
import 'employee_attendance_check_in_page.dart';
import 'employee_attendance_detail_dialog.dart';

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
    final schedules = ref.watch(employeeTodayScheduleReadProvider(ownerId));
    final serverTime = ref.watch(serverTimeProvider);
    final history = ref.watch(employeeAttendanceHistoryReadProvider(ownerId));
    final result = history.value;
    final colors = Theme.of(context).colorScheme;

    return EmployeePullToRefresh(
      onRefresh: () => _refreshAttendance(ref, ownerId),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmployeeHeaderBody(
            header: EmployeePageHeading(
              title: 'Presensi',
              subtitle: 'Status hari ini dan riwayat kehadiran.',
              leading: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colors.onPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: FaIcon(
                    FontAwesomeIcons.clipboardCheck,
                    size: 20,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ),
            body: ResponsiveBuilder(
              builder: (context, windowClass) {
                final availability = schedules.value == null
                    ? const EmployeeScheduleAvailability()
                    : EmployeeScheduleAvailability.resolve(
                        schedules.value!.data,
                        now: serverTime ?? DateTime.now().toUtc(),
                      );
                final todayCard = EmployeeSectionCard(
                  title: 'Status hari ini',
                  icon: FontAwesomeIcons.clock,
                  highlighted: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (schedules.value != null) ...[
                        EmployeeScheduleStatusCard(availability: availability),
                        const SizedBox(height: AppSpacing.x4),
                      ],
                      _todayContent(context, ref, ownerId, today),
                      const SizedBox(height: AppSpacing.x4),
                      Builder(
                        builder: (context) {
                          final attendanceResult = today.value;
                          final canCheckIn =
                              schedules.value != null &&
                              !schedules.value!.isOffline &&
                              today.value != null &&
                              !today.value!.isOffline &&
                              today.value!.data.isEmpty &&
                              availability.current != null;
                          return OutlinedButton.icon(
                            onPressed: canCheckIn
                                ? () => _startCheckIn(context, ref, ownerId)
                                : null,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const FaIcon(
                              FontAwesomeIcons.clock,
                              size: 15,
                            ),
                            label: Text(
                              attendanceResult?.data.isNotEmpty == true
                                  ? 'Presensi Hari Ini Tercatat'
                                  : 'Mulai Presensi Hari Ini',
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.x2),
                      Text(
                        'Check-in memerlukan koneksi internet, izin kamera, dan izin lokasi.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                );

                final historySection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _HistorySectionHeader(
                      subtitle: result == null
                          ? 'Catatan yang tersedia dari server.'
                          : '${result.data.data.length} catatan terbaru',
                    ),
                    const SizedBox(height: AppSpacing.x3),
                    if (result != null) ...[
                      if (result.isOffline) ...[
                        EmployeeCachedDataNotice(cachedAt: result.cachedAt),
                        const SizedBox(height: AppSpacing.x4),
                      ],
                      _HistoryList(page: result.data, ownerId: ownerId),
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
                );

                if (windowClass == WindowClass.expanded) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: todayCard),
                      const SizedBox(width: AppSpacing.x5),
                      Expanded(flex: 7, child: historySection),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    todayCard,
                    const SizedBox(height: AppSpacing.x6),
                    historySection,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HistorySectionHeader extends StatelessWidget {
  const _HistorySectionHeader({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.x2,
      runSpacing: AppSpacing.x2,
      children: [
        Text('Riwayat presensi', style: theme.textTheme.titleLarge),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x1 + 2,
          ),
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            subtitle,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.page, required this.ownerId});

  final EmployeeApiPage page;
  final String ownerId;

  @override
  Widget build(BuildContext context) {
    if (page.data.isEmpty) {
      return const _EmptyAttendanceRecord();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in page.data) ...[
          if (item != page.data.first) const SizedBox(height: AppSpacing.x3),
          _AttendanceRecord(
            item: EmployeeAttendanceReadModel.fromResource(item),
            onTap: item['id'] is int || int.tryParse('${item['id']}') != null
                ? () => showDialog<void>(
                    context: context,
                    builder: (_) => EmployeeAttendanceDetailDialog(
                      ownerId: ownerId,
                      attendanceId: int.parse('${item['id']}'),
                    ),
                  )
                : null,
          ),
        ],
      ],
    );
  }
}

Widget _todayContent(
  BuildContext context,
  WidgetRef ref,
  String ownerId,
  AsyncValue<EmployeeReadResult<List<Map<String, Object?>>>> today,
) {
  if (today.value case final result?) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.isOffline) ...[
          EmployeeCachedDataNotice(cachedAt: result.cachedAt),
          const SizedBox(height: AppSpacing.x3),
        ],
        if (result.data.isEmpty)
          const _EmptyTodayAttendance()
        else
          for (final item in result.data)
            _AttendanceRecord(
              item: EmployeeAttendanceReadModel.fromResource(item),
              embedded: true,
            ),
      ],
    );
  }
  if (today.hasError) {
    return AppErrorView(
      message: _safeMessage(today.error ?? Exception()),
      onRetry: () =>
          ref.invalidate(employeeTodayAttendanceReadProvider(ownerId)),
    );
  }
  return const LinearProgressIndicator();
}

class _EmptyTodayAttendance extends StatelessWidget {
  const _EmptyTodayAttendance();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EmployeeInsetBox(
        child: Wrap(
          spacing: AppSpacing.x6,
          runSpacing: AppSpacing.x3,
          children: const [
            EmployeeInfoField(label: 'Tanggal', value: '—'),
            EmployeeInfoField(label: 'Status', value: '—'),
            EmployeeInfoField(label: 'Masuk', value: '—'),
            EmployeeInfoField(label: 'Pulang', value: '—'),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.x2),
      Text(
        'Presensi belum tercatat hari ini.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

class _EmptyAttendanceRecord extends StatelessWidget {
  const _EmptyAttendanceRecord();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: colors.outline, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: colors.onSurface.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const FaIcon(FontAwesomeIcons.calendarCheck, size: 16),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: Text(
                  'Tanggal —',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const EmployeeStatusBadge(status: '—'),
            ],
          ),
          const SizedBox(height: AppSpacing.x3),
          const EmployeeInsetBox(
            child: Wrap(
              spacing: AppSpacing.x6,
              runSpacing: AppSpacing.x3,
              children: [
                EmployeeInfoField(label: 'Masuk', value: '—'),
                EmployeeInfoField(label: 'Pulang', value: '—'),
                EmployeeInfoField(label: 'Jenis', value: '—'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x2),
          Text(
            'Riwayat belum tersedia.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AttendanceRecord extends StatelessWidget {
  const _AttendanceRecord({
    required this.item,
    this.embedded = false,
    this.onTap,
  });

  final EmployeeAttendanceReadModel item;
  final bool embedded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (!embedded) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Center(
                    child: FaIcon(
                      FontAwesomeIcons.calendarCheck,
                      size: 16,
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.x3),
            ],
            Expanded(
              child: Text(
                item.attendanceDate == null
                    ? 'Tanggal tidak tersedia'
                    : _formatDate(item.attendanceDate),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (item.status != null) EmployeeStatusBadge(status: item.status!),
          ],
        ),
        if (item.clockIn != null ||
            item.clockOut != null ||
            item.attendanceType != null) ...[
          const SizedBox(height: AppSpacing.x3),
          EmployeeInsetBox(
            child: Wrap(
              spacing: AppSpacing.x6,
              runSpacing: AppSpacing.x3,
              children: [
                if (item.clockIn != null)
                  EmployeeInfoField(
                    label: 'Masuk',
                    value: _formatTime(item.clockIn),
                  ),
                if (item.clockOut != null)
                  EmployeeInfoField(
                    label: 'Pulang',
                    value: _formatTime(item.clockOut),
                  ),
                if (item.attendanceType != null)
                  EmployeeInfoField(
                    label: 'Jenis',
                    value: item.attendanceType!,
                  ),
              ],
            ),
          ),
        ],
      ],
    );

    if (embedded) return body;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: colors.outline, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: colors.onSurface.withValues(alpha: 0.07),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: body,
        ),
      ),
    );
  }
}

Future<void> _startCheckIn(
  BuildContext context,
  WidgetRef ref,
  String ownerId,
) async {
  final session = ref.read(sessionManagerProvider).value;
  if (session?.status != SessionStatus.authenticated ||
      session?.serverRole != 'employee' ||
      session?.serverUserId != ownerId) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sesi tidak tersedia. Masuk kembali untuk check-in.'),
      ),
    );
    return;
  }

  try {
    final connection = await ref
        .read(networkConnectivityProvider)
        .checkStatus();
    if (!context.mounted) return;
    if (!connection.hasNetworkInterface) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check-in memerlukan koneksi internet.')),
      );
      return;
    }
  } on Object {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Check-in memerlukan koneksi internet.')),
    );
    return;
  }

  if (context.mounted) context.push(EmployeeAttendanceCheckInPage.routePath);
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

Future<void> _refreshAttendance(WidgetRef ref, String ownerId) async {
  try {
    await Future.wait<Object?>([
      ref.refresh(employeeTodayAttendanceReadProvider(ownerId).future),
      ref.refresh(employeeAttendanceHistoryReadProvider(ownerId).future),
    ]);
  } on Object {
    // The providers retain the request error for their existing error states.
  }
}
