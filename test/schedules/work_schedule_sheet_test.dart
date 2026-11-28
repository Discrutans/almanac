import 'package:almanac/app/app.dart';
import 'package:almanac/calendar/widgets/forms/event_form_sections.dart';
import 'package:almanac/core/ui/almanac_buttons.dart';
import 'package:almanac/core/ui/almanac_card.dart';
import 'package:almanac/core/ui/almanac_time_field.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/schedules/work_schedule_sheet.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('adding a work schedule uses create hub then planning chrome', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(find.text('Что создать?'), findsOneWidget);
    expect(find.text('Рабочее расписание'), findsWidgets);

    await tester.tap(find.text('Рабочее расписание').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('planning-workspace')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-workspace')), findsNothing);
    expect(find.byKey(WorkScheduleSheet.addTileKey), findsOneWidget);
    expect(find.byType(AlmanacCard), findsWidgets);

    await tester.tap(find.byKey(WorkScheduleSheet.addTileKey));
    await tester.pumpAndSettle();

    expect(find.text('Новое расписание'), findsOneWidget);
    expect(find.byKey(WorkScheduleSheet.formDoneButtonKey), findsNothing);
    expect(find.byType(AlmanacDialogActions), findsNothing);
    expect(find.widgetWithText(TextButton, 'Отмена'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Добавить'), findsNothing);
    expect(find.text('Готово'), findsOneWidget);
    expect(find.byType(EventFormCard), findsNothing);
    expect(find.byType(EventFormDateTimeRow), findsOneWidget);
    expect(find.byType(EventColorSection), findsOneWidget);
    expect(find.byType(AlmanacTimeRangeFields), findsWidgets);
    expect(find.text('Дата начала'), findsOneWidget);
    expect(find.text('Ещё параметры'), findsOneWidget);
    expect(find.text('Тип ставки'), findsNothing);

    await tester.ensureVisible(find.text('Ещё параметры'));
    await tester.tap(find.text('Ещё параметры'));
    await tester.pumpAndSettle();
    expect(find.text('Тип ставки'), findsOneWidget);
    expect(find.text('Скрыть параметры'), findsOneWidget);
  });
}
