import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/forms/checklist_editor.dart';
import 'package:almanac/calendar/widgets/forms/checklist_view.dart';
import 'package:almanac/calendar/widgets/forms/create_event_dialog.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_buttons.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('checklist composer sits under items in the form body', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();

    const viewport = Size(390, 844);
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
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
            brightness: Brightness.dark,
          ),
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () {
                      CreateEventDialog.show(
                        context: context,
                        date: DateTime(2026, 10, 28),
                        existingEvents: const [],
                        onPersist: (_) async {},
                        initialKind: CalendarEntryKind.checklist,
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(ChecklistEditor), findsOneWidget);
    expect(find.byType(AlmanacDoneButton), findsOneWidget);
    expect(find.byKey(ChecklistComposer.composerKey), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    final composerField = find.descendant(
      of: find.byKey(ChecklistComposer.composerKey),
      matching: find.byType(TextField),
    );
    await tester.enterText(composerField, 'Корневая задача');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('Корневая задача'), findsOneWidget);
    final item = tester.getRect(find.text('Корневая задача'));
    final composer = tester.getRect(find.byKey(ChecklistComposer.composerKey));
    final done = tester.getRect(find.text('Готово'));
    expect(composer.top, greaterThanOrEqualTo(item.bottom - 1));
    expect(composer.bottom, lessThanOrEqualTo(done.top + 1));
  });
}
