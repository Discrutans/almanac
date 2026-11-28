import 'package:almanac/app/app.dart';
import 'package:almanac/calendar/widgets/forms/event_form_sections.dart';
import 'package:almanac/core/ui/almanac_buttons.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/finance/savings_goals_sheet.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('adding a savings goal uses create hub then event-style form', (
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
    expect(find.text('Цель накопления'), findsWidgets);

    await tester.tap(find.text('Цель накопления').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('planning-workspace')), findsOneWidget);
    expect(find.byKey(SavingsGoalsSheet.addTileKey), findsOneWidget);

    await tester.tap(find.byKey(SavingsGoalsSheet.addTileKey));
    await tester.pumpAndSettle();

    expect(find.text('Новая цель'), findsOneWidget);
    expect(find.byType(AlmanacDialogActions), findsNothing);
    expect(find.byType(EventFormCard), findsNothing);
    expect(find.byType(EventFormDateTimeRow), findsOneWidget);
    expect(find.byType(EventColorSection), findsOneWidget);
    expect(find.text('Ещё параметры'), findsOneWidget);
    expect(find.text('Как приходят деньги'), findsNothing);

    await tester.ensureVisible(find.text('Ещё параметры'));
    await tester.tap(find.text('Ещё параметры'));
    await tester.pumpAndSettle();
    expect(find.text('Как приходят деньги'), findsOneWidget);
    expect(find.text('Аванс и зарплата'), findsOneWidget);
    expect(find.text('Финансовая подушка'), findsOneWidget);
  });
}
