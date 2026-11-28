import 'package:almanac/calendar/widgets/chrome/create_hub_sheet.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/ui/almanac_scroll.dart';
import 'package:almanac/core/ui/almanac_sheets.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/platform/high_refresh_rate.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HighRefreshRate.configure enables pointer resampling', () async {
    await HighRefreshRate.configure();
    expect(GestureBinding.instance.resamplingEnabled, isTrue);
  });

  test('AlmanacScrollBehavior accepts mouse, trackpad and stylus', () {
    const behavior = AlmanacScrollBehavior();
    expect(
      behavior.dragDevices,
      containsAll({
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      }),
    );
  });

  testWidgets('sheet physics stays always-scrollable over platform physics', (
    tester,
  ) async {
    late ScrollPhysics physics;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AlmanacScrollBehavior(),
        home: Builder(
          builder: (context) {
            physics = AlmanacScroll.sheetPhysics(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(physics, isA<AlwaysScrollableScrollPhysics>());
    expect(physics.parent, isA<ClampingScrollPhysics>());
  });

  test('week carousel prefetch grows with column width', () {
    expect(
      weekCarouselCacheExtent(80),
      80 * AlmanacScroll.carouselPrefetchColumns,
    );
    expect(weekCarouselCacheExtent(0), AlmanacScroll.listCacheExtent);
  });

  testWidgets('sheet content stays scrollable after a dismiss drag', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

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
        scrollBehavior: const AlmanacScrollBehavior(),
        home: const MediaQuery(
          data: MediaQueryData(size: Size(400, 800)),
          child: _ScrollSheetHarness(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Scroll panel'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final handle = find.byType(AlmanacPanelDragHandle);
    expect(handle, findsOneWidget);
    await tester.drag(handle, const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('row 0'), findsOneWidget);

    await tester.drag(find.text('row 0'), const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet FormHost uses CustomScrollView with list cacheExtent', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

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
        scrollBehavior: const AlmanacScrollBehavior(),
        home: const MediaQuery(
          data: MediaQueryData(size: Size(400, 800)),
          child: _ScrollSheetHarness(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final scroller = tester.widget<CustomScrollView>(
      find.byType(CustomScrollView).first,
    );
    expect(scroller.cacheExtent, AlmanacScroll.listCacheExtent);
    expect(scroller.clipBehavior, Clip.hardEdge);
  });

  testWidgets('keyboard insets do not shrink the sheet chrome', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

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
        scrollBehavior: const AlmanacScrollBehavior(),
        home: const MediaQuery(
          data: MediaQueryData(size: Size(400, 800)),
          child: _ScrollSheetHarness(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final titleBefore = tester.getRect(find.text('Scroll panel'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();

    final titleAfter = tester.getRect(find.text('Scroll panel'));
    expect(titleAfter.top, closeTo(titleBefore.top, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hug create hub does not overflow on a short desktop window', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 520));
    addTearDown(() => tester.binding.setSurfaceSize(null));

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
        scrollBehavior: const AlmanacScrollBehavior(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    CreateHubSheet.show(
                      context: context,
                      access: const ProfileAccess(
                        ProfileKind.booking,
                        ProfileRole.owner,
                      ),
                    );
                  },
                  child: const Text('open-hub'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open-hub'));
    await tester.pumpAndSettle();

    expect(find.text('Что создать?'), findsOneWidget);
    expect(find.text('Событие'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _ScrollSheetHarness extends StatelessWidget {
  const _ScrollSheetHarness();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () {
            showAlmanacSheet<void>(
              context: context,
              title: 'Scroll panel',
              child: Column(
                children: [
                  for (var i = 0; i < 24; i++)
                    SizedBox(height: 48, child: Text('row $i')),
                ],
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    );
  }
}
