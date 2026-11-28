import 'package:almanac/calendar/widgets/chrome/calendar_create_bar.dart';
import 'package:almanac/calendar/widgets/forms/create_event_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/almanac_layout_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('english 360 opens appearance and create without overflow', (
    tester,
  ) async {
    await pumpAlmanacPhone(tester, languageCode: 'en');

    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Месяц'), findsNothing);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-workspace')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Month'), findsOneWidget);

    await tester.tap(find.byType(CalendarCreateBar));
    await tester.pumpAndSettle();
    expect(find.text('What to create?'), findsOneWidget);
    expect(find.text('Work schedule'), findsOneWidget);
    expect(find.text('Savings goal'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Event'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('create-event-workspace')), findsOneWidget);
    expect(find.byType(CreateEventDialog), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
