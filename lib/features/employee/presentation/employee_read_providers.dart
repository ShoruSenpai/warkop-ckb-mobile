import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/session_manager.dart';
import '../../../core/session/session_state.dart';
import '../data/employee_api_provider.dart';
import '../data/employee_api.dart';
import '../data/employee_read_repository.dart';

final employeeReadOwnerProvider = Provider<String?>((ref) {
  final session = ref.watch(sessionManagerProvider).asData?.value;
  if (session?.status != SessionStatus.authenticated) return null;
  return session?.serverUserId;
});

final employeeProfileReadProvider = FutureProvider.autoDispose
    .family<EmployeeReadResult<Map<String, Object?>>, String>(
      (ref, ownerId) => ref
          .watch(employeeReadRepositoryProvider)
          .getProfile(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final employeeTodayScheduleReadProvider = FutureProvider.autoDispose
    .family<EmployeeReadResult<List<Map<String, Object?>>>, String>(
      (ref, ownerId) => ref
          .watch(employeeReadRepositoryProvider)
          .getTodaySchedule(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final employeeScheduleDetailReadProvider = FutureProvider.autoDispose
    .family<
      EmployeeReadResult<Map<String, Object?>>,
      ({String ownerId, int scheduleId})
    >((ref, request) {
      return ref
          .watch(employeeReadRepositoryProvider)
          .getSchedule(
            ownerUserId: request.ownerId,
            scheduleId: request.scheduleId,
          );
    }, retry: (_, _) => null);

final employeeTodayAttendanceReadProvider = FutureProvider.autoDispose
    .family<EmployeeReadResult<List<Map<String, Object?>>>, String>(
      (ref, ownerId) => ref
          .watch(employeeReadRepositoryProvider)
          .getTodayAttendances(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final employeeAttendanceHistoryReadProvider = FutureProvider.autoDispose
    .family<EmployeeReadResult<EmployeeApiPage>, String>(
      (ref, ownerId) => ref
          .watch(employeeReadRepositoryProvider)
          .getAttendances(ownerUserId: ownerId, perPage: 15),
      retry: (_, _) => null,
    );

final employeeAttendanceDetailReadProvider = FutureProvider.autoDispose
    .family<
      EmployeeReadResult<Map<String, Object?>>,
      ({String ownerId, int attendanceId})
    >((ref, request) {
      return ref
          .watch(employeeReadRepositoryProvider)
          .getAttendance(
            ownerUserId: request.ownerId,
            attendanceId: request.attendanceId,
          );
    }, retry: (_, _) => null);

final employeeAttendanceDetailCachedReadProvider = FutureProvider.autoDispose
    .family<
      EmployeeReadResult<Map<String, Object?>>?,
      ({String ownerId, int attendanceId})
    >((ref, request) {
      return ref
          .watch(employeeReadRepositoryProvider)
          .getCachedAttendance(
            ownerUserId: request.ownerId,
            attendanceId: request.attendanceId,
          );
    }, retry: (_, _) => null);
