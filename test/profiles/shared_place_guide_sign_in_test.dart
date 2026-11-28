import 'package:almanac/cloud/firebase_bootstrap.dart';
import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/firebase_project_store.dart';
import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/profiles/shared_place_guide.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:almanac/state/space_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

class _ReauthCloud extends MemorySpaceCloud {
  @override
  Future<void> signInOwner() async {
    throw const GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: '[16] Account reauth failed',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
    setFirebaseProjectConfigForTest(
      const FirebaseProjectConfig(
        apiKey: 'test-key',
        projectId: 'test-project',
        googleClientId: 'desktop.apps.googleusercontent.com',
      ),
    );
  });

  tearDown(() {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
  });

  testWidgets('owner reauth shows a dialog in the create sheet, not a snack', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final l10n = AppLocalizations(const Locale('ru'));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.discrutans.almanac/signing'),
      (call) async => 'AB:CD:EF',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDataStoreProvider.overrideWithValue(store),
          spaceCloudProvider.overrideWithValue(_ReauthCloud()),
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
                      role: SharedPlaceRole.owner,
                      kind: ProfileKind.collaborative,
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
    expect(
      find.widgetWithText(FilledButton, l10n.sharedPlaceCreateAction),
      findsOneWidget,
    );
    expect(find.text(l10n.spaceNameLabel), findsOneWidget);
    expect(find.text(l10n.spaceOwnerNameLabel), findsOneWidget);
    expect(find.text(l10n.spaceJoinAddField), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'Мария');
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.sharedPlaceCreateAction),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text(l10n.googleSignInFailed), findsWidgets);
    expect(find.text(l10n.googleSignInAccountReauth), findsWidgets);
    expect(find.textContaining('GoogleSignInException'), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, l10n.done));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(l10n.googleSignInAccountReauth), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}
