import 'package:almanac/booking/booking_offer_form_sheet.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/platform/session_types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/almanac_layout_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, String>?> openSheet(
    WidgetTester tester, {
    required List<SessionFormField> fields,
    String? guestName,
  }) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      MaterialApp(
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
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    result = await BookingOfferFormSheet.show(
                      context: context,
                      fields: fields,
                      guestName: guestName,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('text fields use a text keyboard and require a value', (
    tester,
  ) async {
    await openSheet(
      tester,
      fields: const [SessionFormField(id: 'note', label: 'Комментарий')],
    );
    expect(find.text('Записаться на это время'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.text);
    await tester.tap(find.text('Записаться'));
    await tester.pumpAndSettle();
    expect(
      find.text('Напишите хотя бы один вопрос — например «Имя»'),
      findsOneWidget,
    );
  });

  testWidgets('select field submits the chosen option', (tester) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      MaterialApp(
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
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    result = await BookingOfferFormSheet.show(
                      context: context,
                      fields: const [
                        SessionFormField(
                          id: 'cut',
                          label: 'Стрижка',
                          kind: SessionFormFieldKind.select,
                          options: ['короткая', 'длинная'],
                        ),
                      ],
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('длинная'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Записаться'));
    await tester.pumpAndSettle();
    expect(result, {'cut': 'длинная'});
  });

  testWidgets('keyboard leaves name field and select marks visible', (
    tester,
  ) async {
    const viewport = Size(360, 780);
    const keyboard = 280.0;
    await tester.binding.setSurfaceSize(viewport);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetViewInsets();
      tester.binding.setSurfaceSize(null);
    });

    await openSheet(
      tester,
      fields: const [
        SessionFormField(id: 'name', label: 'Имя', required: true),
        SessionFormField(
          id: 'cut',
          label: 'Стрижка',
          kind: SessionFormFieldKind.select,
          options: ['короткая', 'длинная'],
        ),
      ],
      guestName: 'Гость',
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    tester.view.viewInsets = logicalViewPadding(tester, bottom: keyboard);
    await tester.pump();
    await tester.pump();

    final keyboardTop = viewport.height - keyboard;
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThan(keyboardTop + 0.5),
    );
    expect(
      tester.getRect(find.text('короткая')).bottom,
      lessThan(keyboardTop + 0.5),
    );
    expect(
      tester.getRect(find.text('длинная')).bottom,
      lessThan(keyboardTop + 0.5),
    );
    expect(
      tester.getRect(find.text('Записаться')).bottom,
      lessThan(keyboardTop + 0.5),
    );
  });
}
