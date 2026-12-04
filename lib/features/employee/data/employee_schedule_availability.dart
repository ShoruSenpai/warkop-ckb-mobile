import 'employee_read_models.dart';

/// Resolves schedule availability using the Asia/Jakarta wall clock.
///
/// Schedule dates and times from the Employee API are local WIB values, so
/// they are compared as UTC-shaped calendar values after converting [now] to
/// UTC+7. This keeps the comparison independent of the device timezone.
final class EmployeeScheduleAvailability {
  const EmployeeScheduleAvailability({
    this.current,
    this.next,
    this.currentStart,
    this.currentEnd,
  });

  final EmployeeScheduleReadModel? current;
  final EmployeeScheduleReadModel? next;
  final DateTime? currentStart;
  final DateTime? currentEnd;

  /// Returns `true` when [todayAttendances] already contains a record for
  /// [current] (ignoring earlier shifts whose window has already ended).
  bool hasAttendanceForCurrent(List<Map<String, Object?>> todayAttendances) =>
      _findRecordForCurrent(todayAttendances) != null;

  /// Returns `true` when [todayAttendances] has an open (`clock_out == null`)
  /// attendance record belonging to [current]. Once the next shift starts,
  /// earlier open attendances return `false` so they cannot be checked out.
  bool hasOpenAttendanceForCurrent(
    List<Map<String, Object?>> todayAttendances,
  ) {
    final record = _findRecordForCurrent(todayAttendances);
    if (record == null) return false;
    final clockOut = record['clock_out'];
    return clockOut == null ||
        (clockOut is String && clockOut.trim().isEmpty);
  }

  Map<String, Object?>? _findRecordForCurrent(
    List<Map<String, Object?>> todayAttendances,
  ) {
    final active = current;
    if (active == null || todayAttendances.isEmpty) return null;

    for (final record in todayAttendances) {
      final scheduleId =
          _parseInt(record['schedule_id']) ??
          _parseInt(record['employee_schedule_id']);
      if (scheduleId != null && active.id != null) {
        if (scheduleId == active.id) return record;
        continue;
      }

      final clockInWib = _parseWibDateTime(record['clock_in']);
      if (clockInWib != null && currentStart != null && currentEnd != null) {
        if (!clockInWib.isBefore(currentStart!) &&
            clockInWib.isBefore(currentEnd!)) {
          return record;
        }
        continue;
      }

      if (clockInWib == null &&
          record['attendance_date'] == active.scheduleDate) {
        return record;
      }
    }

    return null;
  }

  static int? _parseInt(Object? value) => switch (value) {
    int id => id,
    String id => int.tryParse(id),
    _ => null,
  };

  static DateTime? _parseWibDateTime(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    final raw = value.trim();
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    if (RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(raw)) {
      return parsed.toUtc().add(const Duration(hours: 7));
    }
    return DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
    );
  }

  static EmployeeScheduleAvailability resolve(
    List<Map<String, Object?>> resources, {
    required DateTime now,
  }) {
    final wibNow = now.toUtc().add(const Duration(hours: 7));
    final candidates =
        <({EmployeeScheduleReadModel model, DateTime start, DateTime end})>[];

    for (final resource in resources) {
      final model = EmployeeScheduleReadModel.fromResource(resource);
      final dateParts = model.scheduleDate?.split('-');
      final startParts = model.startTime?.split(':');
      final endParts = model.endTime?.split(':');
      if (dateParts?.length != 3 ||
          startParts == null ||
          endParts == null ||
          startParts.length < 2 ||
          endParts.length < 2) {
        continue;
      }

      final year = int.tryParse(dateParts![0]);
      final month = int.tryParse(dateParts[1]);
      final day = int.tryParse(dateParts[2]);
      final startHour = int.tryParse(startParts[0]);
      final startMinute = int.tryParse(startParts[1]);
      final endHour = int.tryParse(endParts[0]);
      final endMinute = int.tryParse(endParts[1]);
      if ([
        year,
        month,
        day,
        startHour,
        startMinute,
        endHour,
        endMinute,
      ].any((part) => part == null)) {
        continue;
      }

      try {
        final start = DateTime.utc(
          year!,
          month!,
          day!,
          startHour!,
          startMinute!,
        );
        var end = DateTime.utc(year, month, day, endHour!, endMinute!);
        if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
        candidates.add((model: model, start: start, end: end));
      } on ArgumentError {
        continue;
      }
    }

    candidates.sort((a, b) => a.start.compareTo(b.start));
    for (final candidate in candidates) {
      if (!wibNow.isBefore(candidate.start) && wibNow.isBefore(candidate.end)) {
        return EmployeeScheduleAvailability(
          current: candidate.model,
          currentStart: candidate.start,
          currentEnd: candidate.end,
        );
      }
    }
    for (final candidate in candidates) {
      if (candidate.start.isAfter(wibNow)) {
        return EmployeeScheduleAvailability(next: candidate.model);
      }
    }
    return const EmployeeScheduleAvailability();
  }
}
