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
    this.latitude,
    this.longitude,
    this.selfieImageUrl,
    this.isVerifiedByAdmin,
    this.employeeCode,
    this.employeeFullName,
  });

  factory EmployeeAttendanceReadModel.fromResource(
    Map<String, Object?> resource,
  ) {
    final employee = resource['employee'];
    final employeeResource =
        employee is Map && employee.keys.every((key) => key is String)
        ? Map<String, Object?>.from(employee)
        : const <String, Object?>{};
    return EmployeeAttendanceReadModel(
      id: _integer(resource['id']),
      attendanceDate: _string(resource['attendance_date']),
      clockIn: _string(resource['clock_in']),
      clockOut: _string(resource['clock_out']),
      attendanceType: _string(resource['attendance_type']),
      status: _string(resource['status']),
      latitude: _string(resource['latitude']),
      longitude: _string(resource['longitude']),
      selfieImageUrl: _string(resource['selfie_image_url']),
      isVerifiedByAdmin: resource['is_verified_by_admin'] is bool
          ? resource['is_verified_by_admin'] as bool
          : null,
      employeeCode: _string(employeeResource['employee_code']),
      employeeFullName: _string(employeeResource['full_name']),
    );
  }

  final int? id;
  final String? attendanceDate;
  final String? clockIn;
  final String? clockOut;
  final String? attendanceType;
  final String? status;
  final String? latitude;
  final String? longitude;
  final String? selfieImageUrl;
  final bool? isVerifiedByAdmin;
  final String? employeeCode;
  final String? employeeFullName;
}

int? _integer(Object? value) => switch (value) {
  int id => id,
  String id => int.tryParse(id),
  _ => null,
};

String? _string(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
