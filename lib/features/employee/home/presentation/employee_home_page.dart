import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/responsive/device_classification.dart';
import '../../../../app/responsive/responsive_builder.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/providers/network_providers.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../data/employee_read_models.dart';
import '../../data/employee_read_repository.dart';
import '../../data/employee_schedule_availability.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_design_components.dart';
import '../../presentation/employee_pull_to_refresh.dart';
import '../../presentation/employee_read_providers.dart';
import '../../presentation/employee_schedule_status_card.dart';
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
    final serverTime = ref.watch(serverTimeProvider);
    final profileResult = profile.value;
    final scheduleAvailability = EmployeeScheduleAvailability.resolve(
      schedules.value?.data ?? const [],
      now: serverTime ?? DateTime.now().toUtc(),
    );

    return EmployeePullToRefresh(
      onRefresh: () => _refreshHome(ref, ownerId),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmployeeHeaderBody(
            header: _HomeHeading(state: profile, serverTime: serverTime),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (profileResult != null && profileResult.isOffline) ...[
                  EmployeeCachedDataNotice(cachedAt: profileResult.cachedAt),
                  const SizedBox(height: AppSpacing.x3),
                ] else if (profile.hasError) ...[
                  AppErrorView(
                    message: _safeMessage(profile.error ?? Exception()),
                    onRetry: () =>
                        ref.invalidate(employeeProfileReadProvider(ownerId)),
                  ),
                  const SizedBox(height: AppSpacing.x3),
                ],
                ResponsiveBuilder(
                  builder: (context, windowClass) {
                    final attendancePanel =
                        _ReadPanel<List<Map<String, Object?>>>(
                          title: 'Presensi hari ini',
                          icon: FontAwesomeIcons.userClock,
                          highlighted: true,
                          state: attendances,
                          onRetry: () => ref.invalidate(
                            employeeTodayAttendanceReadProvider(ownerId),
                          ),
                          emptyTitle: 'Belum ada catatan presensi',
                          emptyMessage:
                              'Catatan presensi hari ini belum tersedia.',
                          emptyContent: _EmptyHomeAttendance(
                            availability: scheduleAvailability,
                          ),
                          content: (items) => _AttendanceContent(
                            items: items,
                            availability: scheduleAvailability,
                          ),
                        );
                    final schedulePanel =
                        _ReadPanel<List<Map<String, Object?>>>(
                          title: 'Jadwal hari ini',
                          icon: FontAwesomeIcons.calendarDay,
                          state: schedules,
                          onRetry: () => ref.invalidate(
                            employeeTodayScheduleReadProvider(ownerId),
                          ),
                          emptyTitle: 'Belum ada jadwal',
                          emptyMessage: 'Jadwal kerja hari ini belum tersedia.',
                          emptyContent: const _EmptyScheduleContent(),
                          content: (items) => _ScheduleContent(items: items),
                        );

                    if (windowClass == WindowClass.expanded) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: attendancePanel),
                          const SizedBox(width: AppSpacing.x4),
                          Expanded(child: schedulePanel),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        attendancePanel,
                        const SizedBox(height: AppSpacing.x5),
                        schedulePanel,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHeading extends StatelessWidget {
  const _HomeHeading({required this.state, required this.serverTime});

  final AsyncValue<EmployeeReadResult<Map<String, Object?>>> state;
  final DateTime? serverTime;

  @override
  Widget build(BuildContext context) {
    final result = state.value;
    final profile = result == null
        ? null
        : EmployeeProfileViewData.fromResource(result.data);
    final isLive = result != null && !result.isOffline;
    final resolvedServerTime = serverTime ?? (isLive ? result.cachedAt : null);

    return EmployeePageHeading(
      title: profile?.fullName ?? 'Beranda',
      eyebrow: profile?.fullName == null
          ? 'Ringkasan aktivitas'
          : 'Halo, selamat datang',
      leading: EmployeeAvatar(
        name: profile?.fullName,
        radius: 24,
        inverse: true,
      ),
      trailing: _HeaderDateBadge(
        dateLabel: _shortTodayLabel(),
        isLive: isLive,
        serverTime: resolvedServerTime,
      ),
      pill: profile?.position != null
          ? EmployeeHeaderPill(
              icon: FontAwesomeIcons.briefcase,
              label: profile!.position!,
            )
          : null,
    );
  }
}

class _HeaderDateBadge extends StatelessWidget {
  const _HeaderDateBadge({
    required this.dateLabel,
    required this.isLive,
    this.serverTime,
  });

  final String dateLabel;
  final bool isLive;
  final DateTime? serverTime;

  String _connectedLabel() {
    if (serverTime == null) return 'Terhubung';
    final local = serverTime!.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return 'Terhubung - $hh:$mm WIB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLive) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.statusLive,
                ),
              ),
              const SizedBox(width: AppSpacing.x1),
              Text(
                _connectedLabel(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
        ],
        Text(
          dateLabel,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: colors.onPrimaryContainer.withValues(alpha: 0.88),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ReadPanel<T> extends StatelessWidget {
  const _ReadPanel({
    required this.title,
    required this.icon,
    required this.state,
    required this.onRetry,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.content,
    this.emptyContent,
    this.highlighted = false,
  });

  final String title;
  final FaIconData icon;
  final AsyncValue<EmployeeReadResult<T>> state;
  final VoidCallback onRetry;
  final String emptyTitle;
  final String emptyMessage;
  final Widget Function(T data) content;
  final Widget? emptyContent;
  final bool highlighted;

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
                  ? emptyContent ??
                        AppEmptyState(title: emptyTitle, message: emptyMessage)
                  : content(result.data),
            ],
          )
        : state.hasError
        ? AppErrorView(
            message: _safeMessage(state.error ?? Exception()),
            onRetry: onRetry,
          )
        : const LinearProgressIndicator();

    return EmployeeSectionCard(
      title: title,
      icon: icon,
      highlighted: highlighted,
      child: body,
    );
  }

  bool _isEmpty(T data) => data is List && data.isEmpty;
}

class _ScheduleContent extends StatelessWidget {
  const _ScheduleContent({required this.items});

  final List<Map<String, Object?>> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items) ...[
        if (item != items.first) const Divider(height: AppSpacing.x6),
        _ScheduleRow(item: EmployeeScheduleReadModel.fromResource(item)),
      ],
    ],
  );
}

class _EmptyScheduleContent extends StatelessWidget {
  const _EmptyScheduleContent();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('—', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: AppSpacing.x3),
      const EmployeeInsetBox(
        child: Wrap(
          spacing: AppSpacing.x6,
          runSpacing: AppSpacing.x3,
          children: [
            EmployeeInfoField(label: 'Tanggal', value: '—'),
            EmployeeInfoField(label: 'Waktu kerja', value: '—'),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.x2),
      Text(
        'Jadwal hari ini belum tersedia.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.item});

  final EmployeeScheduleReadModel item;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        item.shiftName ?? 'Jadwal kerja',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (item.scheduleDate != null ||
          item.startTime != null ||
          item.endTime != null) ...[
        const SizedBox(height: AppSpacing.x3),
        EmployeeInsetBox(
          child: Wrap(
            spacing: AppSpacing.x6,
            runSpacing: AppSpacing.x3,
            children: [
              if (item.scheduleDate != null)
                EmployeeInfoField(
                  label: 'Tanggal',
                  value: _date(item.scheduleDate),
                ),
              if (item.startTime != null || item.endTime != null)
                EmployeeInfoField(
                  label: 'Waktu kerja',
                  value: [
                    item.startTime,
                    item.endTime,
                  ].whereType<String>().map(_time).join(' - '),
                ),
            ],
          ),
        ),
      ],
      _ScheduleDetailButton(scheduleId: item.id),
    ],
  );
}

class _ScheduleDetailButton extends StatelessWidget {
  const _ScheduleDetailButton({required this.scheduleId});

  final int? scheduleId;

  @override
  Widget build(BuildContext context) {
    if (scheduleId == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.x3),
      child: FilledButton.tonalIcon(
        onPressed: () => context.push('/employee/schedules/$scheduleId'),
        style: FilledButton.styleFrom(
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.primary,
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: const FaIcon(FontAwesomeIcons.arrowUpRightFromSquare, size: 14),
        label: const Text('Lihat detail jadwal'),
      ),
    );
  }
}

class _AttendanceContent extends StatelessWidget {
  const _AttendanceContent({required this.items, required this.availability});

  final List<Map<String, Object?>> items;
  final EmployeeScheduleAvailability availability;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EmployeeScheduleStatusCard(availability: availability),
      const SizedBox(height: AppSpacing.x4),
      for (final item in items) ...[
        if (item != items.first) const Divider(height: AppSpacing.x6),
        _AttendanceSummary(
          item: EmployeeAttendanceReadModel.fromResource(item),
        ),
      ],
    ],
  );
}

class _EmptyHomeAttendance extends StatelessWidget {
  const _EmptyHomeAttendance({required this.availability});

  final EmployeeScheduleAvailability availability;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EmployeeScheduleStatusCard(availability: availability),
      const SizedBox(height: AppSpacing.x4),
      const EmployeeInsetBox(
        child: Wrap(
          spacing: AppSpacing.x6,
          runSpacing: AppSpacing.x3,
          children: [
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

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({required this.item});

  final EmployeeAttendanceReadModel item;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (item.status != null)
        Align(
          alignment: Alignment.centerLeft,
          child: EmployeeStatusBadge(status: item.status!),
        ),
      if (item.attendanceDate != null ||
          item.clockIn != null ||
          item.clockOut != null) ...[
        if (item.status != null) const SizedBox(height: AppSpacing.x3),
        EmployeeInsetBox(
          child: Wrap(
            spacing: AppSpacing.x6,
            runSpacing: AppSpacing.x3,
            children: [
              if (item.attendanceDate != null)
                EmployeeInfoField(
                  label: 'Tanggal',
                  value: _date(item.attendanceDate),
                ),
              if (item.clockIn != null)
                EmployeeInfoField(label: 'Masuk', value: _time(item.clockIn)),
              if (item.clockOut != null)
                EmployeeInfoField(label: 'Pulang', value: _time(item.clockOut)),
            ],
          ),
        ),
      ],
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

String _shortTodayLabel() {
  const weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final today = DateTime.now();
  return '${weekdays[today.weekday - 1]}, ${today.day} ${months[today.month - 1]}';
}

String _safeMessage(Object error) =>
    error is AppException ? error.userMessage : 'Data belum dapat dimuat.';

Future<void> _refreshHome(WidgetRef ref, String ownerId) async {
  try {
    await Future.wait<Object?>([
      ref.refresh(employeeProfileReadProvider(ownerId).future),
      ref.refresh(employeeTodayScheduleReadProvider(ownerId).future),
      ref.refresh(employeeTodayAttendanceReadProvider(ownerId).future),
    ]);
  } on Object {
    // The providers retain the request error for their existing error states.
  }
}
