import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/providers/network_providers.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/session/session_state.dart';
import '../data/employee_api_provider.dart';
import '../data/employee_api.dart';
import '../data/employee_read_repository.dart';

/// Reloads all Employee workspace GET providers in parallel.
///
/// Used by pull-to-refresh on Home, Presensi, and Profile so refreshing from
/// any Employee page updates the entire workspace consistently.
Future<void> refreshAllEmployeeData(WidgetRef ref, String ownerId) async {
  Future<void> safeRefresh(Future<Object?> Function() run) async {
    try {
      await run();
    } on Object {
      // Individual providers retain their error state for UI error views.
    }
  }

  await Future.wait<void>([
    safeRefresh(() => ref.refresh(employeeProfileReadProvider(ownerId).future)),
    safeRefresh(
      () => ref.refresh(employeeTodayScheduleReadProvider(ownerId).future),
    ),
    safeRefresh(
      () => ref.refresh(employeeTodayAttendanceReadProvider(ownerId).future),
    ),
    safeRefresh(
      () => ref.refresh(employeeAttendanceHistoryReadProvider(ownerId).future),
    ),
    safeRefresh(
      () => ref.refresh(employeeTomorrowScheduleReadProvider(ownerId).future),
    ),
  ]);
}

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

final employeeTomorrowScheduleReadProvider = FutureProvider.autoDispose
    .family<EmployeeReadResult<EmployeeApiPage>, String>((ref, ownerId) {
      final now = ref.watch(serverTimeProvider) ?? DateTime.now().toUtc();
      final tomorrowWib = now.toUtc().add(const Duration(hours: 7, days: 1));
      final ymd =
          '${tomorrowWib.year.toString().padLeft(4, '0')}-'
          '${tomorrowWib.month.toString().padLeft(2, '0')}-'
          '${tomorrowWib.day.toString().padLeft(2, '0')}';
      return ref
          .watch(employeeReadRepositoryProvider)
          .getSchedules(ownerUserId: ownerId, from: ymd, to: ymd, perPage: 10);
    }, retry: (_, _) => null);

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
