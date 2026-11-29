import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/attendance/presentation/employee_attendance_page.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';

void main() {
  testWidgets('renders read-only history and labels cached GET data', (
    tester,
  ) async {
    final savedAt = DateTime(2026, 11, 29, 8, 5);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: [
                {
                  'attendance_date': '2026-11-29',
                  'clock_in': '2026-11-29T08:00:00+07:00',
                  'clock_out': null,
                  'attendance_type': 'regular',
                  'status': 'present',
                },
              ],
              source: CachedGetSource.network,
              cachedAt: savedAt,
            ),
          ),
          employeeAttendanceHistoryReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: EmployeeApiPage(
                data: [
                  {
                    'id': 21,
                    'attendance_date': '2026-11-28',
                    'clock_in': '2026-11-28T08:02:00+07:00',
                    'clock_out': '2026-11-28T16:04:00+07:00',
                    'attendance_type': 'regular',
                    'status': 'present',
                    'is_verified_by_admin': true,
                  },
                ],
                links: const {},
                meta: const {'current_page': 1, 'last_page': 1},
              ),
              source: CachedGetSource.cache,
              cachedAt: savedAt,
            ),
          ),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Riwayat presensi'), findsOneWidget);
    expect(find.text('28/11/2026'), findsOneWidget);
    expect(find.text('08:02'), findsOneWidget);
    expect(find.text('16:04'), findsOneWidget);
    expect(find.text('present'), findsNWidgets(2));
    expect(find.textContaining('Data tersimpan offline'), findsOneWidget);
    expect(find.text('Status hari ini'), findsOneWidget);
    final checkIn = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Mulai Presensi Hari Ini'),
    );
    expect(checkIn.onPressed, isNull);
    expect(
      find.text('Proses check-in akan tersedia pada tahap berikutnya.'),
      findsOneWidget,
    );
    expect(find.text('Check-in'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows empty history without fabricating records', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: const [],
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 11, 29),
            ),
          ),
          employeeAttendanceHistoryReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: const EmployeeApiPage(data: [], links: {}, meta: {}),
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 11, 29),
            ),
          ),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum ada riwayat presensi'), findsOneWidget);
    expect(find.text('Check-in'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not request history without an authenticated owner', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue(null),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) => throw StateError('Today GET must not run'),
          ),
          employeeAttendanceHistoryReadProvider.overrideWith(
            (ref, owner) => throw StateError('History GET must not run'),
          ),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Sesi tidak tersedia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('maps history error safely and retries only after user action', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: const [],
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 11, 29),
            ),
          ),
          employeeAttendanceHistoryReadProvider.overrideWith((ref, owner) {
            attempts++;
            if (attempts == 1) {
              return Future.error(const NetworkException(), StackTrace.current);
            }
            return Future.value(
              EmployeeReadResult(
                data: const EmployeeApiPage(data: [], links: {}, meta: {}),
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 11, 29),
              ),
            );
          }),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Tidak dapat terhubung ke server'),
      findsOneWidget,
    );
    expect(attempts, 1);
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Belum ada riwayat presensi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
