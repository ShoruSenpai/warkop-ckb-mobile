import 'employee_read_models.dart';

/// Resolves schedule availability using the Asia/Jakarta wall clock.
///
/// Schedule dates and times from the Employee API are local WIB values, so
/// they are compared as UTC-shaped calendar values after converting [now] to
/// UTC+7. This keeps the comparison independent of the device timezone.
final class EmployeeScheduleAvailability {
  const EmployeeScheduleAvailability({this.current, this.next});

  final EmployeeScheduleReadModel? current;
  final EmployeeScheduleReadModel? next;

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
        return EmployeeScheduleAvailability(current: candidate.model);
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
