import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/providers/network_providers.dart';
import 'package:warkop_ckb_mobile/shared/widgets/app_empty_state.dart';
import 'package:warkop_ckb_mobile/features/employee/attendance/presentation/employee_attendance_page.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_api.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';

void main() {
  testWidgets('disables check-in before the next scheduled shift', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          serverTimeProvider.overrideWith(_FixedServerTime.new),
          employeeTodayScheduleReadProvider.overrideWith((ref, owner) async {
            return EmployeeReadResult(
              data: const [
                {
                  'id': 4,
                  'shift_name': 'Shift Siang',
                  'schedule_date': '2026-06-03',
                  'start_time': '11:00:00',
                  'end_time': '19:00:00',
                },
              ],
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 6, 3, 9),
            );
          }),
          employeeTodayAttendanceReadProvider.overrideWith((ref, owner) async {
            return EmployeeReadResult(
              data: const [],
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 6, 3, 9),
            );
          }),
          employeeAttendanceHistoryReadProvider.overrideWith((
            ref,
            owner,
          ) async {
            return EmployeeReadResult(
              data: const EmployeeApiPage(data: [], links: {}, meta: {}),
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 6, 3, 9),
            );
          }),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pumpAndSettle();

    final checkIn = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Mulai Presensi Hari Ini'),
    );
    expect(checkIn.onPressed, isNull);
    expect(find.text('Jadwal presensi selanjutnya'), findsOneWidget);
    expect(find.text('Shift Siang'), findsOneWidget);
    expect(
      find.textContaining('Belum memasuki waktu presensi'),
      findsOneWidget,
    );
  });

  testWidgets('shows empty attendance and history cards with dash values', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeTodayScheduleReadProvider.overrideWith((ref, owner) async {
            return EmployeeReadResult(
              data: const [],
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 6, 3),
            );
          }),
          employeeTodayAttendanceReadProvider.overrideWith((ref, owner) async {
            return EmployeeReadResult(
              data: const [],
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 6, 3),
            );
          }),
          employeeAttendanceHistoryReadProvider.overrideWith((
            ref,
            owner,
          ) async {
            return EmployeeReadResult(
              data: const EmployeeApiPage(data: [], links: {}, meta: {}),
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 6, 3),
            );
          }),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada jadwal presensi'), findsOneWidget);
    expect(find.text('Riwayat belum tersedia.'), findsOneWidget);
    expect(find.text('Tanggal'), findsWidgets);
    expect(find.text('—'), findsWidgets);
    expect(find.byType(AppEmptyState), findsNothing);
  });

  testWidgets(
    'allows check-in only during a current schedule without attendance',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            employeeReadOwnerProvider.overrideWithValue('server-user-1'),
            serverTimeProvider.overrideWith(_FixedServerTime.new),
            employeeTodayScheduleReadProvider.overrideWith((ref, owner) async {
              return EmployeeReadResult(
                data: const [
                  {
                    'id': 5,
                    'shift_name': 'Shift Pagi',
                    'schedule_date': '2026-06-03',
                    'start_time': '08:00:00',
                    'end_time': '16:00:00',
                  },
                ],
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 6, 3, 9),
              );
            }),
            employeeTodayAttendanceReadProvider.overrideWith((
              ref,
              owner,
            ) async {
              return EmployeeReadResult(
                data: const [],
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 6, 3, 9),
              );
            }),
            employeeAttendanceHistoryReadProvider.overrideWith((
              ref,
              owner,
            ) async {
              return EmployeeReadResult(
                data: const EmployeeApiPage(data: [], links: {}, meta: {}),
                source: CachedGetSource.network,
                cachedAt: DateTime(2026, 6, 3, 9),
              );
            }),
          ],
          child: const MaterialApp(home: EmployeeAttendancePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Mulai Presensi Hari Ini'),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.text('Jadwal presensi saat ini'), findsOneWidget);
    },
  );

  testWidgets('renders read-only history and labels cached GET data', (
    tester,
  ) async {
    final savedAt = DateTime(2026, 11, 29, 8, 5);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          serverTimeProvider.overrideWith(_FixedNovemberServerTime.new),
          employeeTodayScheduleReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: const [
                {
                  'id': 6,
                  'shift_name': 'Shift Pagi',
                  'schedule_date': '2026-11-29',
                  'start_time': '08:00:00',
                  'end_time': '16:00:00',
                },
              ],
              source: CachedGetSource.network,
              cachedAt: savedAt,
            ),
          ),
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
      find.widgetWithText(OutlinedButton, 'Presensi Hari Ini Tercatat'),
    );
    expect(checkIn.onPressed, isNull);
    expect(find.text('Jadwal presensi saat ini'), findsOneWidget);
    expect(
      find.textContaining('Check-in memerlukan koneksi internet'),
      findsOneWidget,
    );
    expect(find.text('Check-in'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens cached attendance detail and updates it from Laravel', (
    tester,
  ) async {
    final savedAt = DateTime(2026, 11, 29, 8);
    final latest = Completer<EmployeeReadResult<Map<String, Object?>>>();
    var fetchedOwner = '';
    var fetchedAttendance = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeTodayAttendanceReadProvider.overrideWith(
            (ref, owner) async => EmployeeReadResult(
              data: const [],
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
                    'attendance_date': '2026-11-29',
                    'clock_in': '2026-11-29T08:00:00+07:00',
                    'clock_out': null,
                    'attendance_type': 'regular',
                    'status': 'present',
                  },
                ],
                links: const {},
                meta: const {},
              ),
              source: CachedGetSource.network,
              cachedAt: savedAt,
            ),
          ),
          employeeAttendanceDetailCachedReadProvider.overrideWith((
            ref,
            request,
          ) async {
            return EmployeeReadResult(
              data: {
                'id': request.attendanceId,
                'attendance_date': '2026-11-29',
                'clock_in': '2026-11-29T08:00:00+07:00',
                'clock_out': null,
                'attendance_type': 'regular',
                'status': 'present',
                'latitude': '-6.2',
                'longitude': '106.8',
                'selfie_image_url': 'https://r2.example.test/cached.webp',
                'is_verified_by_admin': false,
                'employee': {
                  'employee_code': 'CK-2024-018',
                  'full_name': 'Demo Karyawan',
                },
              },
              source: CachedGetSource.cache,
              cachedAt: savedAt,
            );
          }),
          employeeAttendanceDetailReadProvider.overrideWith((ref, request) {
            fetchedOwner = request.ownerId;
            fetchedAttendance = request.attendanceId;
            return latest.future;
          }),
        ],
        child: const MaterialApp(home: EmployeeAttendancePage()),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('29/11/2026'));
    await tester.pump();
    await tester.pump();

    expect(fetchedOwner, 'server-user-1');
    expect(fetchedAttendance, 21);
    expect(find.text('Detail presensi'), findsOneWidget);
    expect(find.textContaining('Data tersimpan offline'), findsOneWidget);
    expect(find.text('CK-2024-018'), findsOneWidget);
    expect(find.text('-6.2'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    latest.complete(
      EmployeeReadResult(
        data: {
          'id': 21,
          'attendance_date': '2026-11-29',
          'clock_in': '2026-11-29T08:04:00+07:00',
          'clock_out': null,
          'attendance_type': 'regular',
          'status': 'present',
          'latitude': '-6.2',
          'longitude': '106.8',
          'selfie_image_url': 'https://r2.example.test/server.webp',
          'is_verified_by_admin': true,
          'employee': {
            'employee_code': 'CK-2024-018',
            'full_name': 'Demo Karyawan',
          },
        },
        source: CachedGetSource.network,
        cachedAt: DateTime(2026, 11, 30, 10),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Terverifikasi'), findsOneWidget);
    expect(find.textContaining('Data tersimpan offline'), findsNothing);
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

    expect(find.text('Riwayat belum tersedia.'), findsOneWidget);
    expect(find.text('Tanggal'), findsWidgets);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('—'), findsWidgets);
    expect(find.byType(AppEmptyState), findsNothing);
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
    expect(find.text('Riwayat belum tersedia.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FixedServerTime extends ServerTimeNotifier {
  @override
  DateTime? build() => DateTime.utc(2026, 6, 3, 3);
}

class _FixedNovemberServerTime extends ServerTimeNotifier {
  @override
  DateTime? build() => DateTime.utc(2026, 11, 29, 3);
}
