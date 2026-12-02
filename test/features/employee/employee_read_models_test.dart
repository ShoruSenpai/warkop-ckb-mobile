import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_models.dart';

void main() {
  test(
    'maps schedule fields from the Laravel resource and tolerates nulls',
    () {
      final schedule = EmployeeScheduleReadModel.fromResource({
        'id': '7',
        'shift_name': ' Pagi ',
        'schedule_date': '2026-11-30',
        'start_time': '08:00:00',
        'end_time': null,
        'position': 'ignored',
      });

      expect(schedule.id, 7);
      expect(schedule.shiftName, 'Pagi');
      expect(schedule.scheduleDate, '2026-11-30');
      expect(schedule.startTime, '08:00:00');
      expect(schedule.endTime, isNull);
    },
  );

  test('maps attendance response fields without exposing unrelated values', () {
    final attendance = EmployeeAttendanceReadModel.fromResource({
      'id': 21,
      'attendance_date': '2026-11-30',
      'clock_in': '2026-11-30T08:00:00+07:00',
      'clock_out': null,
      'attendance_type': 'regular',
      'status': 'present',
      'latitude': '-6.2',
      'longitude': '106.81',
      'selfie_image_url': 'https://example.test/private-image',
      'is_verified_by_admin': true,
      'employee': {
        'employee_code': 'CK-2024-018',
        'full_name': 'Demo Karyawan',
      },
    });

    expect(attendance.id, 21);
    expect(attendance.attendanceDate, '2026-11-30');
    expect(attendance.clockIn, '2026-11-30T08:00:00+07:00');
    expect(attendance.clockOut, isNull);
    expect(attendance.attendanceType, 'regular');
    expect(attendance.status, 'present');
    expect(attendance.latitude, '-6.2');
    expect(attendance.longitude, '106.81');
    expect(attendance.selfieImageUrl, 'https://example.test/private-image');
    expect(attendance.isVerifiedByAdmin, isTrue);
    expect(attendance.employeeCode, 'CK-2024-018');
    expect(attendance.employeeFullName, 'Demo Karyawan');
    expect(attendance.toString(), isNot(contains('private-image')));
  });
}
