import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/data/employee_read_repository.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';
import 'package:warkop_ckb_mobile/features/employee/schedule/presentation/employee_schedule_detail_page.dart';

void main() {
  testWidgets('schedule detail renders verified fields and returns to Home', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/employee/home',
      routes: [
        GoRoute(
          path: '/employee/home',
          builder: (context, state) => const Scaffold(body: Text('Home')),
        ),
        GoRoute(
          path: '/employee/schedules/:scheduleId',
          builder: (context, state) =>
              const Scaffold(body: EmployeeScheduleDetailPage()),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeReadOwnerProvider.overrideWithValue('server-user-1'),
          employeeScheduleDetailReadProvider.overrideWith((ref, request) async {
            expect(request.ownerId, 'server-user-1');
            expect(request.scheduleId, 7);
            return EmployeeReadResult(
              data: {
                'id': 7,
                'shift_name': 'Pagi',
                'schedule_date': '2026-11-30',
                'start_time': '08:00:00',
                'end_time': '16:00:00',
              },
              source: CachedGetSource.network,
              cachedAt: DateTime(2026, 11, 30, 8),
            );
          }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.push('/employee/schedules/7');
    await tester.pumpAndSettle();
    expect(find.text('Detail jadwal'), findsOneWidget);
    expect(find.text('Pagi'), findsOneWidget);
    expect(find.text('2026-11-30'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('16:00'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
