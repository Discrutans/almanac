import 'package:almanac/calendar/widgets/forms/reminder_offset_block.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _harness({required Widget child}) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: buildAlmanacTheme(
      seedColor: Colors.blue,
      brightness: Brightness.light,
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('reminder settings tile opens a wheel dialog', (tester) async {
    var minutes = 15;
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _harness(
        child: AlmanacReminderOffsetTile(
          minutesBefore: minutes,
          onChanged: (value) => minutes = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('For new events'), findsOneWidget);
    expect(find.text('15 min before'), findsOneWidget);
    expect(find.byType(ListWheelScrollView), findsNothing);

    await tester.tap(find.byKey(AlmanacReminderOffsetTile.tileKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byType(AlmanacWheelPickerDialog), findsOneWidget);
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
    expect(find.text('days'), findsOneWidget);
    expect(find.text('hours'), findsOneWidget);
    expect(find.text('minutes'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(minutes, 15);
    expect(find.byType(AlmanacWheelPickerDialog), findsNothing);
  });
}
