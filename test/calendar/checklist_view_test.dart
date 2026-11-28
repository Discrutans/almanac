import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/forms/checklist_view.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget home) {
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
    home: Scaffold(body: home),
  );
}

void main() {
  testWidgets('edit row shows × quantity without a popup menu', (tester) async {
    var items = const [
      ChecklistItem(id: 'squat', title: 'Приседания', quantity: 12),
    ];

    await tester.pumpWidget(
      _app(
        ChecklistView(
          items: items,
          mode: ChecklistViewMode.edit,
          onChanged: (next) => items = next,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('× 12'), findsOneWidget);
    expect(find.byKey(const ValueKey('checklist-qty-squat')), findsOneWidget);
    expect(find.byIcon(Icons.dialpad_outlined), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle_rounded), findsOneWidget);
    expect(find.byIcon(Icons.subdirectory_arrow_right_rounded), findsWidgets);
    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.byKey(ChecklistComposer.composerKey), findsOneWidget);
    expect(find.text('Приседания'), findsOneWidget);

    final item = tester.getRect(find.text('Приседания'));
    final composer = tester.getRect(find.byKey(ChecklistComposer.composerKey));
    expect(composer.top, greaterThanOrEqualTo(item.bottom - 1));
  });

  testWidgets('composer stays below a newly added item', (tester) async {
    var items = const <ChecklistItem>[];

    await tester.pumpWidget(
      _app(
        ChecklistView(
          items: items,
          mode: ChecklistViewMode.edit,
          onChanged: (next) => items = next,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final composerField = find.descendant(
      of: find.byKey(ChecklistComposer.composerKey),
      matching: find.byType(TextField),
    );
    await tester.enterText(composerField, 'Молоко');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _app(
        ChecklistView(
          items: items,
          mode: ChecklistViewMode.edit,
          onChanged: (next) => items = next,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(items.single.title, 'Молоко');
    expect(find.text('Молоко'), findsOneWidget);
    final item = tester.getRect(find.text('Молоко'));
    final composer = tester.getRect(find.byKey(ChecklistComposer.composerKey));
    expect(composer.top, greaterThanOrEqualTo(item.bottom - 1));
  });

  testWidgets('event view shows a drum for quick quantity edits', (
    tester,
  ) async {
    var items = const [ChecklistItem(id: 'milk', title: 'Молоко', quantity: 2)];

    await tester.pumpWidget(
      _app(ChecklistView(items: items, onChanged: (next) => items = next)),
    );
    await tester.pumpAndSettle();

    expect(find.text('× 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('checklist-qty-milk')), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
  });
}
