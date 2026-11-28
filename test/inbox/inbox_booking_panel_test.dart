import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/inbox/inbox_booking_panel.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:almanac/state/space_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('booking panel shows future confirmed names on 360', (
    tester,
  ) async {
    final now = DateTime.now();
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeProfileIdProvider.overrideWithValue('studio'),
          spaceRequestsProvider.overrideWith((ref, spaceId) async {
            return [
              SpaceBookingRequest(
                id: 'past',
                spaceId: spaceId,
                serviceId: 's1',
                start: now.subtract(const Duration(hours: 3)),
                end: now.subtract(const Duration(hours: 2)),
                memberId: 'old',
                fields: const {'name': 'Прошедший'},
                status: SpaceRequestStatus.confirmed,
              ),
              SpaceBookingRequest(
                id: 'soon',
                spaceId: spaceId,
                serviceId: 's1',
                start: now.add(const Duration(hours: 2)),
                end: now.add(const Duration(hours: 3)),
                memberId: 'new',
                fields: const {'name': 'Клиент'},
                status: SpaceRequestStatus.confirmed,
              ),
            ];
          }),
        ],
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
            brightness: Brightness.light,
          ),
          home: const Scaffold(body: InboxBookingPanel()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Клиент'), findsOneWidget);
    expect(find.text('Прошедший'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
