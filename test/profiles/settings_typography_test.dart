import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/theme/almanac_tokens.dart';
import 'package:almanac/core/ui/almanac_scroll.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/profiles/settings_sheet.dart';
import 'package:almanac/profiles/settings_typography.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('settings type maps onto the app textTheme roles', () {
    final base = buildAlmanacTheme(
      seedColor: Colors.blue,
      brightness: Brightness.light,
    );
    final themed = AlmanacSettingsType.apply(base);
    final muted =
        (base.extension<AlmanacColors>() ?? AlmanacColors.of(base.colorScheme))
            .muted;

    final geometry = base.typography.englishLike;
    expect(
      themed.listTileTheme.titleTextStyle?.fontSize,
      geometry.titleSmall?.fontSize,
    );
    expect(themed.listTileTheme.titleTextStyle?.fontWeight, FontWeight.w600);
    expect(
      themed.listTileTheme.subtitleTextStyle?.fontSize,
      geometry.bodySmall?.fontSize,
    );
    expect(themed.listTileTheme.subtitleTextStyle?.color, muted);
    expect(
      themed.textTheme.bodyMedium?.fontFamily,
      base.textTheme.bodyMedium?.fontFamily,
    );
  });

  testWidgets('settings chrome uses theme sizes for titles, rows and hints', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    const viewport = Size(360, 780);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() async {
      tester.view.resetPhysicalSize();
      await tester.binding.setSurfaceSize(null);
    });

    final theme = buildAlmanacTheme(
      seedColor: Colors.blue,
      brightness: Brightness.light,
    );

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
          scrollBehavior: const AlmanacScrollBehavior(),
          theme: theme,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => SettingsSheet.show(context),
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

    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();

    final sectionFinder = find.text('Вид');
    final live = Theme.of(tester.element(sectionFinder)).textTheme;
    final section = tester.widget<Text>(sectionFinder);
    expect(section.style?.fontSize, live.labelSmall?.fontSize);
    expect(section.style?.fontWeight, live.labelSmall?.fontWeight);
    expect(section.style?.letterSpacing, 0.8);

    final cardTitle = tester.widget<Text>(find.text('Недельная сетка'));
    expect(cardTitle.style?.fontSize, live.titleSmall?.fontSize);
    expect(cardTitle.style?.fontWeight, live.titleSmall?.fontWeight);

    final hint = tester.widget<Text>(
      find.text('Сколько дней видно в недельном виде'),
    );
    expect(hint.style?.fontSize, live.bodySmall?.fontSize);

    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();

    final language = tester.widget<Text>(find.text('Язык'));
    expect(language.style?.fontSize, live.titleSmall?.fontSize);

    final hintsTile = find.widgetWithText(ListTile, 'Подсказки');
    final tileTheme = ListTileTheme.of(tester.element(hintsTile));
    expect(tileTheme.titleTextStyle?.fontSize, live.titleSmall?.fontSize);
    expect(tileTheme.titleTextStyle?.fontWeight, live.titleSmall?.fontWeight);
    expect(tileTheme.subtitleTextStyle?.fontSize, live.bodySmall?.fontSize);
    expect(tester.takeException(), isNull);
  });
}
