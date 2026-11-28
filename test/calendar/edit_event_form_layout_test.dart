import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/forms/edit_event_dialog.dart';
import 'package:almanac/calendar/widgets/forms/event_create_form_layout.dart';
import 'package:almanac/calendar/widgets/forms/event_form_sections.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_buttons.dart';
import 'package:almanac/data/events/recurrence_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalender/kalender.dart';

Widget _app({required Widget home}) {
  return MaterialApp(
    locale: const Locale('ru'),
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
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('edit event uses the same field grid as create', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final event = AppEvent(
      id: 'span',
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 11, 1, 8),
        end: DateTime(2026, 11, 3, 10, 30),
      ),
      title: 'Рубеж',
      startTime: '08:00',
      endTime: '10:30',
      color: Colors.orange,
      interaction: EventInteraction.allowNone(),
    );

    AppEvent? saved;
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditEventDialog(
              event: event,
              existingEvents: [event],
              onSave:
                  (
                    updated, {
                    recurrenceScope = RecurrenceEditScope.wholeSeries,
                  }) async {
                    saved = updated;
                  },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EventCreateFormLayout), findsOneWidget);
    expect(find.byType(EventFormCard), findsNothing);
    expect(find.text('Начало'), findsWidgets);
    expect(find.text('Конец'), findsWidgets);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(EventCreateFormLayout)),
    );
    expect(
      find.text(l10n.eventFormDateShort(DateTime(2026, 11, 1))),
      findsOneWidget,
    );
    expect(
      find.text(l10n.eventFormDateShort(DateTime(2026, 11, 3))),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byType(AlmanacDoneButton));
    await tester.tap(find.byType(AlmanacDoneButton));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.start.toLocal(), DateTime(2026, 11, 1, 8));
    expect(saved!.end.toLocal(), DateTime(2026, 11, 3, 10, 30));
  });
}
