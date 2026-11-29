final class EmployeeScheduleReadModel {
  const EmployeeScheduleReadModel({
    this.id,
    this.shiftName,
    this.scheduleDate,
    this.startTime,
    this.endTime,
  });

  factory EmployeeScheduleReadModel.fromResource(
    Map<String, Object?> resource,
  ) => EmployeeScheduleReadModel(
    id: _integer(resource['id']),
    shiftName: _string(resource['shift_name']),
    scheduleDate: _string(resource['schedule_date']),
    startTime: _string(resource['start_time']),
    endTime: _string(resource['end_time']),
  );

  final int? id;
  final String? shiftName;
  final String? scheduleDate;
  final String? startTime;
  final String? endTime;
}

final class EmployeeAttendanceReadModel {
  const EmployeeAttendanceReadModel({
    this.id,
    this.attendanceDate,
    this.clockIn,
    this.clockOut,
    this.attendanceType,
    this.status,
  });

  factory EmployeeAttendanceReadModel.fromResource(
    Map<String, Object?> resource,
  ) => EmployeeAttendanceReadModel(
    id: _integer(resource['id']),
    attendanceDate: _string(resource['attendance_date']),
    clockIn: _string(resource['clock_in']),
    clockOut: _string(resource['clock_out']),
    attendanceType: _string(resource['attendance_type']),
    status: _string(resource['status']),
  );

  final int? id;
  final String? attendanceDate;
  final String? clockIn;
  final String? clockOut;
  final String? attendanceType;
  final String? status;
}

int? _integer(Object? value) => switch (value) {
  int id => id,
  String id => int.tryParse(id),
  _ => null,
};

String? _string(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
