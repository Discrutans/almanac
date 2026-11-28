import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/almanac_layout_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('personal inbox on 360 opens unscheduled without overflow', (
    tester,
  ) async {
    await pumpAlmanacPhone(tester);

    await tester.tap(find.byIcon(Icons.inbox_outlined));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('inbox-workspace')), findsOneWidget);
    expect(find.text('Заметка без даты'), findsOneWidget);
    expect(find.text('Входящие'), findsNothing);
    expect(find.text('Запись'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
