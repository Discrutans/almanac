import 'package:almanac/app/app.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_create_bar.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_top_nav_bar.dart';
import 'package:almanac/calendar/widgets/forms/checklist_view.dart';
import 'package:almanac/calendar/widgets/forms/create_event_dialog.dart';
import 'package:almanac/calendar/widgets/forms/reminder_field.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/almanac_layout_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalDataStore> pumpApp(WidgetTester tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> openCreateEvent(WidgetTester tester) async {
    await tester.tap(find.byType(CalendarCreateBar));
    await tester.pumpAndSettle();
    expect(find.text('Что создать?'), findsOneWidget);
    await tester.tap(find.text('Событие'));
    await tester.pumpAndSettle();
    expect(find.text('Что создать?'), findsNothing);
  }

  testWidgets('create event occupies the main calendar chrome', (tester) async {
    final store = await pumpApp(tester);

    expect(find.text('Список'), findsOneWidget);
    await openCreateEvent(tester);

    expect(
      find.byKey(const ValueKey('create-event-workspace')),
      findsOneWidget,
    );
    expect(find.byType(CreateEventDialog), findsOneWidget);
    expect(find.text('Создать событие'), findsNothing);
    expect(find.text('Что создать?'), findsNothing);
    expect(find.text('Список'), findsNothing);
    expect(find.text('Неделя'), findsNothing);
    expect(find.text('Месяц'), findsNothing);
    expect(find.text('Год'), findsNothing);
    expect(find.text('Событие'), findsOneWidget);
    expect(find.text('Заметка'), findsOneWidget);
    expect(find.text('Чек-лист'), findsOneWidget);
    expect(find.text('Готово'), findsOneWidget);
    expect(find.byKey(CalendarCreateBar.clearButtonKey), findsOneWidget);
    expect(find.text('Название'), findsWidgets);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CreateEventDialog)),
    );
    final navBar = tester.widget<CalendarTopNavBar>(
      find.byType(CalendarTopNavBar),
    );
    expect(navBar.title, l10n.dayHeaderTitle(DateTime.now()));
    expect(navBar.title.contains('-'), isFalse);

    await tester.enterText(
      find.byType(TextField).first,
      'Полноэкранная встреча',
    );
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('create-event-workspace')), findsNothing);
    expect(find.text('Список'), findsOneWidget);
    expect(find.text('Готово'), findsNothing);
    expect(
      store.eventRepository
          .getMasterEvents(profileId: 'default')
          .any((event) => event.title == 'Полноэкранная встреча'),
      isTrue,
    );
  });

  testWidgets('close button exits create without saving', (tester) async {
    final store = await pumpApp(tester);
    await openCreateEvent(tester);

    expect(
      find.byKey(const ValueKey('create-event-workspace')),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, 'Черновик');
    await tester.tap(find.byKey(CalendarCreateBar.clearButtonKey));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('create-event-workspace')), findsNothing);
    expect(find.text('Готово'), findsNothing);
    expect(find.text('Список'), findsOneWidget);
    expect(
      store.eventRepository
          .getMasterEvents(profileId: 'default')
          .any((event) => event.title == 'Черновик'),
      isFalse,
    );
  });

  testWidgets('toolbar kind switcher changes the create form', (tester) async {
    await pumpApp(tester);
    await openCreateEvent(tester);

    expect(find.text('Весь день'), findsOneWidget);
    expect(find.text('Длительность'), findsNothing);
    await tester.tap(find.text('Заметка'));
    await tester.pumpAndSettle();
    expect(find.text('Весь день'), findsNothing);
    expect(find.text('Входящие'), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);

    await tester.tap(find.text('Чек-лист'));
    await tester.pumpAndSettle();
    expect(find.text('Входящие'), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);
    expect(find.text('Новая задача'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    final composerField = find.descendant(
      of: find.byKey(ChecklistComposer.composerKey),
      matching: find.byType(TextField),
    );
    await tester.enterText(composerField, 'Корневая задача');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.subdirectory_arrow_right_rounded), findsWidgets);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });

  testWidgets('create event stacks extra time under the main interval', (
    tester,
  ) async {
    await pumpApp(tester);
    await openCreateEvent(tester);

    expect(find.byKey(const ValueKey('add-time-window')), findsOneWidget);
    expect(find.byKey(ReminderIconButton.buttonKey), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('add-time-window')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('remove-time-window-0')), findsOneWidget);

    final extra = tester.getRect(find.byKey(const ValueKey('add-time-window')));
    final notes = tester.getRect(find.text('Заметки'));
    expect(extra.bottom, lessThanOrEqualTo(notes.top + 1));

    await tester.tap(find.text('Весь день'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-time-window')), findsNothing);
    expect(find.byKey(ReminderIconButton.buttonKey), findsNothing);
    expect(find.text('Заметки'), findsOneWidget);
  });

  testWidgets('create event lays out at 360 without overflow', (tester) async {
    await pumpAlmanacPhone(tester);
    await tester.tap(find.byType(CalendarCreateBar));
    await tester.pumpAndSettle();
    expect(find.text('Что создать?'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Событие'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('create-event-workspace')),
      findsOneWidget,
    );
    expect(find.byType(CreateEventDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('Весь день'), findsOneWidget);
    expect(find.byKey(ReminderIconButton.buttonKey), findsOneWidget);
    expect(find.byKey(const ValueKey('add-time-window')), findsOneWidget);
    expect(find.byKey(ReminderField.checkboxKey), findsNothing);
  });

  testWidgets(
    'create event lays out at 360 with textScale 1.6 without overflow',
    (tester) async {
      await pumpAlmanacPhone(tester, textScale: 1.6);
      await tester.tap(find.byType(CalendarCreateBar));
      await tester.pumpAndSettle();
      expect(find.text('Что создать?'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Событие'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('create-event-workspace')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
