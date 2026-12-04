import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/attendance/presentation/employee_attendance_page.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/home/presentation/employee_home_page.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';
import 'package:warkop_ckb_mobile/features/employee/profile/presentation/employee_profile_page.dart';

void main() {
  testWidgets('Home renders cached profile, schedule, and attendance GETs', (
    tester,
  ) async {
    final savedAt = DateTime(2026, 11, 29, 9, 15);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeProfileReadProvider.overrideWith(
            (ref, owner) async => _profileResult(savedAt),
          ),
          employeeTodayScheduleReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: [
                {
                  'id': 7,
                  'shift_name': 'Pagi',
                  'schedule_date': '2026-11-29',
                  'start_time': '08:00:00',
                  'end_time': '16:00:00',
                },
              ],
              source: CachedGetSource.cache,
              cachedAt: savedAt,
            ),
          ),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: [
                {
                  'attendance_date': '2026-11-29',
                  'clock_in': '2026-11-29T08:02:00+07:00',
                  'clock_out': null,
                  'status': 'present',
                },
              ],
              source: CachedGetSource.cache,
              cachedAt: savedAt,
            ),
          ),
        ],
        child: const MaterialApp(home: EmployeeHomePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Priscilla'), findsOneWidget);
    expect(find.text('Jadwal hari ini'), findsOneWidget);
    expect(find.text('Pagi'), findsOneWidget);
    expect(find.text('Presensi hari ini'), findsOneWidget);
    expect(find.text('Lihat detail jadwal'), findsOneWidget);
    expect(find.text('present'), findsOneWidget);
    expect(find.textContaining('Data tersimpan offline'), findsNWidgets(3));
    expect(find.textContaining('WIB'), findsNWidgets(3));
    expect(
      find.textContaining('Validitas token server belum dapat diverifikasi'),
      findsNWidgets(3),
    );
    expect(find.textContaining('29/11/2026'), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile separates employee details from account details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final savedAt = DateTime(2026, 11, 29, 9, 15);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeProfileReadProvider.overrideWith(
            (ref, owner) async => _profileResult(savedAt),
          ),
        ],
        child: const MaterialApp(home: EmployeeProfilePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Data karyawan'), findsOneWidget);
    expect(find.text('Data akun'), findsOneWidget);
    expect(find.text('Jabatan'), findsOneWidget);
    expect(find.text('Barista'), findsOneWidget);
    expect(find.text('Role akun'), findsOneWidget);
    expect(find.text('employee'), findsOneWidget);
    expect(find.textContaining('Data tersimpan offline'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home refresh reloads its GET data when pulled from the top', (
    tester,
  ) async {
    final attempts = <String, int>{};
    Future<EmployeeReadResult<T>> result<T>(String key, T data) async {
      attempts.update(key, (value) => value + 1, ifAbsent: () => 1);
      return EmployeeReadResult(
        data: data,
        source: CachedGetSource.network,
        cachedAt: DateTime(2026, 11, 29),
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeProfileReadProvider.overrideWith(
            (ref, owner) => result('profile', _profileResultData),
          ),
          employeeTodayScheduleReadProvider.overrideWith(
            (ref, owner) => result('schedule', const <Map<String, Object?>>[]),
          ),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) => result('today', const <Map<String, Object?>>[]),
          ),
          employeeAttendanceHistoryReadProvider.overrideWith(
            (ref, owner) => result(
              'history',
              const EmployeeApiPage(data: [], links: {}, meta: {}),
            ),
          ),
        ],
        child: const MaterialApp(home: EmployeeHomePage()),
      ),
    );
    await tester.pumpAndSettle();

    await _pullFromTop(tester);

    expect(attempts, {'profile': 2, 'schedule': 2, 'today': 2, 'history': 1});
  });

  testWidgets(
    'Presensi refresh reloads all Employee data when pulled from the top',
    (tester) async {
      final attempts = <String, int>{};
      Future<EmployeeReadResult<T>> result<T>(String key, T data) async {
        attempts.update(key, (value) => value + 1, ifAbsent: () => 1);
        return EmployeeReadResult(
          data: data,
          source: CachedGetSource.network,
          cachedAt: DateTime(2026, 11, 29),
        );
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            employeeReadOwnerProvider.overrideWithValue('server-user-1'),
            employeeProfileReadProvider.overrideWith(
              (ref, owner) => result('profile', _profileResultData),
            ),
            employeeTodayScheduleReadProvider.overrideWith(
              (ref, owner) => result('schedule', const <Map<String, Object?>>[]),
            ),
            employeeTodayAttendanceReadProvider.overrideWith(
              (ref, owner) => result('today', const <Map<String, Object?>>[]),
            ),
            employeeAttendanceHistoryReadProvider.overrideWith(
              (ref, owner) => result(
                'history',
                const EmployeeApiPage(data: [], links: {}, meta: {}),
              ),
            ),
          ],
          child: const MaterialApp(home: EmployeeAttendancePage()),
        ),
      );
      await tester.pumpAndSettle();

      await _pullFromTop(tester);

      expect(attempts, {
        'profile': 1,
        'schedule': 2,
        'today': 2,
        'history': 2,
      });
    },
  );

  testWidgets('Profile refresh reloads all Employee data when pulled from the top', (
    tester,
  ) async {
    final attempts = <String, int>{};
    Future<EmployeeReadResult<T>> result<T>(String key, T data) async {
      attempts.update(key, (value) => value + 1, ifAbsent: () => 1);
      return EmployeeReadResult(
        data: data,
        source: CachedGetSource.network,
        cachedAt: DateTime(2026, 11, 29),
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeProfileReadProvider.overrideWith(
            (ref, owner) => result('profile', _profileResultData),
          ),
          employeeTodayScheduleReadProvider.overrideWith(
            (ref, owner) => result('schedule', const <Map<String, Object?>>[]),
          ),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) => result('today', const <Map<String, Object?>>[]),
          ),
          employeeAttendanceHistoryReadProvider.overrideWith(
            (ref, owner) => result(
              'history',
              const EmployeeApiPage(data: [], links: {}, meta: {}),
            ),
          ),
        ],
        child: const MaterialApp(home: EmployeeProfilePage()),
      ),
    );
    await tester.pumpAndSettle();

    await _pullFromTop(tester);

    expect(attempts, {'profile': 2, 'schedule': 1, 'today': 1, 'history': 1});
  });

  testWidgets(
    'Profile places its information groups side by side when expanded',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            employeeReadOwnerProvider.overrideWithValue('server-user-1'),
            employeeProfileReadProvider.overrideWith(
              (ref, owner) async => _profileResult(DateTime(2026, 11, 29)),
            ),
          ],
          child: const MaterialApp(home: EmployeeProfilePage()),
        ),
      );
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(800, 1024);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('employee-profile-wide-groups')),
        findsNothing,
      );

      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('employee-profile-wide-groups')),
        findsOneWidget,
      );
      expect(find.text('Data karyawan'), findsOneWidget);
      expect(find.text('Data akun'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Employee pages remain usable at compact, medium, and expanded widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final viewport in [
        const Size(390, 844),
        const Size(800, 1024),
        const Size(1024, 768),
      ]) {
        tester.view.physicalSize = viewport;
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('home-$viewport'),
            overrides: [
              employeeReadOwnerProvider.overrideWithValue('server-user-1'),
              employeeProfileReadProvider.overrideWith(
                (ref, owner) async => _profileResult(DateTime(2026, 11, 29)),
              ),
              employeeTodayScheduleReadProvider.overrideWith(
                (ref, owner) async => EmployeeReadResult(
                  data: const [],
                  source: CachedGetSource.network,
                  cachedAt: DateTime(2026, 11, 29),
                ),
              ),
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
            child: const MaterialApp(home: EmployeeHomePage()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Priscilla'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('attendance-$viewport'),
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
        expect(find.text('Presensi'), findsWidgets);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('profile-$viewport'),
            overrides: [
              employeeReadOwnerProvider.overrideWithValue('server-user-1'),
              employeeProfileReadProvider.overrideWith(
                (ref, owner) async => _profileResult(DateTime(2026, 11, 29)),
              ),
            ],
            child: const MaterialApp(home: EmployeeProfilePage()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Priscilla'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('Home presents safe transport error without exposing details', (
    tester,
  ) async {
    final savedAt = DateTime(2026, 11, 29, 9, 15);
    final container = ProviderContainer(
      overrides: [
        employeeReadOwnerProvider.overrideWithValue('server-user-1'),
        employeeProfileReadProvider.overrideWith(
          (ref, owner) =>
              Future.error(const NetworkException(), StackTrace.current),
        ),
        employeeTodayScheduleReadProvider.overrideWith(
          (ref, owner) async => EmployeeReadResult(
            data: const [],
            source: CachedGetSource.network,
            cachedAt: savedAt,
          ),
        ),
        employeeTodayAttendanceReadProvider.overrideWith(
          (ref, owner) async => EmployeeReadResult(
            data: const [],
            source: CachedGetSource.network,
            cachedAt: savedAt,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: EmployeeHomePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      container.read(employeeProfileReadProvider('server-user-1')).hasError,
      isTrue,
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Tidak dapat terhubung ke server. Periksa koneksi internet.'),
      findsOneWidget,
    );
    expect(find.textContaining('NetworkException'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile retry reloads the GET after a safe error', (
    tester,
  ) async {
    var attempts = 0;
    final savedAt = DateTime(2026, 11, 29, 9, 15);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeProfileReadProvider.overrideWith((ref, owner) {
            attempts++;
            if (attempts == 1) {
              return Future.error(const NetworkException(), StackTrace.current);
            }
            return Future.value(_profileResult(savedAt));
          }),
        ],
        child: const MaterialApp(home: EmployeeProfilePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Tidak dapat terhubung ke server. Periksa koneksi internet.'),
      findsOneWidget,
    );
    expect(attempts, 1);

    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Data karyawan'), findsOneWidget);
    expect(find.text('P'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not request Employee data without authenticated owner', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue(null),
          employeeProfileReadProvider.overrideWith(
            (ref, owner) => throw StateError('Data request must not run'),
          ),
          employeeTodayScheduleReadProvider.overrideWith(
            (ref, owner) => throw StateError('Data request must not run'),
          ),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) => throw StateError('Data request must not run'),
          ),
        ],
        child: const MaterialApp(home: EmployeeHomePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Sesi tidak tersedia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

EmployeeReadResult<Map<String, Object?>> _profileResult(DateTime savedAt) =>
    EmployeeReadResult(
      data: {
        'employee': {
          'employee_code': 'EMP-10',
          'full_name': 'Priscilla',
          'position': 'Barista',
          'phone_number': '08123456789',
          'is_active': true,
        },
        'account': {
          'username': 'pricil',
          'email': 'pricil@example.test',
          'role': 'employee',
        },
      },
      source: CachedGetSource.cache,
      cachedAt: savedAt,
    );

const _profileResultData = <String, Object?>{
  'employee': {'full_name': 'Priscilla'},
  'account': {'role': 'employee'},
};

Future<void> _pullFromTop(WidgetTester tester) async {
  await tester.drag(find.byType(ListView), const Offset(0, 320));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}
