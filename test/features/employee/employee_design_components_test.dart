import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_design_components.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_pull_to_refresh.dart';
import 'package:warkop_ckb_mobile/shared/theme/app_theme.dart';

void main() {
  testWidgets(
    'status badge displays the server value without reinterpreting it',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: EmployeeStatusBadge(status: 'late_review'),
          ),
        ),
      );

      expect(find.text('late_review'), findsOneWidget);
    },
  );

  testWidgets('profile avatar uses initials and a neutral fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Column(
            children: [
              EmployeeAvatar(name: 'Dewi Contoh'),
              EmployeeAvatar(name: null),
            ],
          ),
        ),
      ),
    );

    expect(find.text('DC'), findsOneWidget);
    expect(find.byTooltip('Nama pegawai belum tersedia'), findsOneWidget);
  });

  testWidgets('pull refresh is accepted only from the top of the scroll', (
    tester,
  ) async {
    final controller = ScrollController();
    var refreshCount = 0;
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: EmployeePullToRefresh(
            onRefresh: () async => refreshCount++,
            child: ListView.builder(
              controller: controller,
              physics: const AlwaysScrollableScrollPhysics(),
              itemExtent: 80,
              itemCount: 30,
              itemBuilder: (context, index) => Text('Item $index'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    controller.jumpTo(400);
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, 160));
    await tester.pumpAndSettle();
    expect(refreshCount, 0);

    controller.jumpTo(0);
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, 320));
    await tester.pumpAndSettle();

    expect(refreshCount, 1);
  });
}
