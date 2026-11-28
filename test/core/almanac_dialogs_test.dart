import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _harness({required Widget child}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ru')],
    theme: buildAlmanacTheme(
      seedColor: Colors.teal,
      brightness: Brightness.light,
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('date picker opens with transform transition', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _harness(
        child: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () {
                showAlmanacDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 10, 29),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                );
              },
              child: const Text('open-date'),
            );
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('open-date'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.byType(RepaintBoundary), findsWidgets);
    expect(
      find.ancestor(
        of: find.byType(DatePickerDialog),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.byType(DatePickerDialog),
        matching: find.byType(SlideTransition),
      ),
      findsNothing,
    );
  });

  testWidgets('time picker opens through Almanac dialog route', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _harness(
        child: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () {
                showAlmanacTimePicker(
                  context: context,
                  initialTime: const TimeOfDay(hour: 9, minute: 30),
                  alwaysUse24HourFormat: true,
                );
              },
              child: const Text('open-time'),
            );
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('open-time'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byType(AlmanacTimePickerDialog), findsOneWidget);
    expect(find.byType(TimePickerDialog), findsNothing);
    expect(find.byType(ListWheelScrollView), findsNWidgets(2));
    expect(
      find.ancestor(
        of: find.byType(AlmanacTimePickerDialog),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
  });
}
