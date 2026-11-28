import 'package:almanac/cloud/firebase_bootstrap.dart';
import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/firebase_project_store.dart';
import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/cloud/space_invite.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/profiles/shared_place_guide.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:almanac/state/space_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
    setFirebaseProjectConfigForTest(
      const FirebaseProjectConfig(
        apiKey: 'test-key',
        projectId: 'test-project',
      ),
    );
  });

  tearDown(() {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
  });

  testWidgets('subscribe after paste loads name field without an error dialog', (
    tester,
  ) async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Family',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
      joinFields: const [
        SpaceJoinField(id: 'name', label: 'Имя'),
        SpaceJoinField(id: 'phone', label: 'Телефон'),
      ],
    );
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final l10n = AppLocalizations(const Locale('ru'));
    final link = encodeSpaceInvite(
      SpaceInvite(code: space.inviteCode, kind: space.kind, name: space.name),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDataStoreProvider.overrideWithValue(store),
          spaceCloudProvider.overrideWithValue(cloud),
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
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => SharedPlaceGuide.show(
                      context,
                      role: SharedPlaceRole.join,
                    ),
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

    await tester.enterText(find.byType(TextField).first, link);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Имя'), findsWidgets);
    expect(find.text('Телефон'), findsWidgets);
    expect(find.text(l10n.spaceJoinNeedFields), findsNothing);
    expect(find.textContaining('required:'), findsNothing);

    await tester.tap(
      find.widgetWithText(FilledButton, l10n.spaceJoinSubmit),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(l10n.spaceJoinNeedFields), findsOneWidget);
  });
}
