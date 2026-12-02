import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../shared/theme/app_spacing.dart';
import '../data/employee_schedule_availability.dart';
import 'employee_design_components.dart';

class EmployeeScheduleStatusCard extends StatelessWidget {
  const EmployeeScheduleStatusCard({required this.availability, super.key});

  final EmployeeScheduleAvailability availability;

  @override
  Widget build(BuildContext context) {
    final schedule = availability.current ?? availability.next;
    final title = availability.current != null
        ? 'Jadwal presensi saat ini'
        : availability.next != null
        ? 'Jadwal presensi selanjutnya'
        : 'Tidak ada jadwal presensi';
    final warning = availability.current != null
        ? 'Waktu presensi sedang berlangsung.'
        : availability.next != null
        ? 'Belum memasuki waktu presensi.'
        : 'Jadwal presensi hari ini belum tersedia.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const FaIcon(FontAwesomeIcons.calendarDay, size: 15),
            const SizedBox(width: AppSpacing.x2),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.x3),
        EmployeeInsetBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                schedule?.shiftName ?? '—',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.x3),
              Wrap(
                spacing: AppSpacing.x6,
                runSpacing: AppSpacing.x3,
                children: [
                  EmployeeInfoField(
                    label: 'Tanggal',
                    value: _date(schedule?.scheduleDate),
                  ),
                  EmployeeInfoField(
                    label: 'Waktu presensi',
                    value: schedule == null
                        ? '—'
                        : '${_time(schedule.startTime)} - ${_time(schedule.endTime)}',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.x2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: FaIcon(FontAwesomeIcons.circleInfo, size: 13),
            ),
            const SizedBox(width: AppSpacing.x2),
            Expanded(
              child: Text(
                warning,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _date(String? value) {
    if (value == null) return '—';
    final parts = value.split('-');
    return parts.length == 3 ? '${parts[2]}/${parts[1]}/${parts[0]}' : value;
  }

  String _time(String? value) {
    if (value == null || value.length < 5) return '—';
    return value.substring(0, 5);
  }
}
