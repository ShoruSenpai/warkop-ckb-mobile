import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:warkop_ckb_mobile/shared/widgets/app_button.dart';
import 'package:warkop_ckb_mobile/shared/widgets/app_empty_state.dart';

void main() {
  testWidgets('AppButton renders Font Awesome action icons', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppButton(
            label: 'Contoh aksi',
            icon: FontAwesomeIcons.plus,
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(find.byType(FaIcon), findsOneWidget);
  });

  testWidgets('AppEmptyState renders a Font Awesome status icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppEmptyState(title: 'Kosong', message: 'Belum ada data.'),
        ),
      ),
    );

    expect(find.byType(FaIcon), findsOneWidget);
  });
}
