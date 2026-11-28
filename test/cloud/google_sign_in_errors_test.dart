import 'package:almanac/cloud/firebase_bootstrap.dart';
import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/firebase_project_store.dart';
import 'package:almanac/cloud/google_sign_in_errors.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

void main() {
  GoogleSignInException exception(
    GoogleSignInExceptionCode code, {
    String? description,
    Object? details,
  }) {
    return GoogleSignInException(
      code: code,
      description: description,
      details: details,
    );
  }

  test('user canceled is not a config failure', () {
    expect(
      classifyGoogleSignInError(
        exception(GoogleSignInExceptionCode.canceled),
      ),
      GoogleOwnerSignInIssue.canceled,
    );
    expect(
      classifyGoogleSignInError(
        exception(GoogleSignInExceptionCode.interrupted),
      ),
      GoogleOwnerSignInIssue.canceled,
    );
  });

  test('canceled with [16] reauth is SHA / account, not user dismiss', () {
    expect(
      classifyGoogleSignInError(
        exception(
          GoogleSignInExceptionCode.canceled,
          description: '[16] Account reauth failed',
        ),
      ),
      GoogleOwnerSignInIssue.accountReauth,
    );
    expect(
      classifyGoogleSignInError(
        StateError('canceled [16] Account reauth failed'),
      ),
      GoogleOwnerSignInIssue.accountReauth,
    );
  });

  test('missing serverClientId maps to not configured', () {
    expect(
      classifyGoogleSignInError(
        exception(
          GoogleSignInExceptionCode.clientConfigurationError,
          description: 'serverClientId must be provided on Android',
        ),
      ),
      GoogleOwnerSignInIssue.notConfigured,
    );
    expect(
      classifyGoogleSignInError(
        StateError('serverClientId must be provided on Android'),
      ),
      GoogleOwnerSignInIssue.notConfigured,
    );
  });

  test('other GoogleSignInException is a short failure, not toString dump', () {
    final error = exception(
      GoogleSignInExceptionCode.unknownError,
      description: 'network',
    );
    expect(classifyGoogleSignInError(error), GoogleOwnerSignInIssue.failed);
    final l10n = AppLocalizations(const Locale('ru'));
    final message = googleOwnerSignInMessage(l10n, GoogleOwnerSignInIssue.failed);
    expect(message, isNot(contains('GoogleSignInException')));
    expect(message, isNot(contains(error.toString())));
  });

  test('quota and random errors stay unmapped', () {
    expect(classifyGoogleSignInError(StateError('space not found')), isNull);
    expect(classifyGoogleSignInError(Exception('permission-denied')), isNull);
  });

  test('native web client id is googleServerClientId, never desktop clientId', () {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
    setFirebaseProjectConfigForTest(
      const FirebaseProjectConfig(
        apiKey: 'key',
        projectId: 'demo',
        googleClientId: 'desktop-client.apps.googleusercontent.com',
        googleServerClientId: 'web-client.apps.googleusercontent.com',
      ),
    );
    expect(nativeGoogleServerClientId(), 'web-client.apps.googleusercontent.com');
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
    setFirebaseProjectConfigForTest(
      const FirebaseProjectConfig(
        apiKey: 'key',
        projectId: 'demo',
        googleClientId: 'desktop-client.apps.googleusercontent.com',
      ),
    );
    expect(nativeGoogleServerClientId(), isNull);
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
  });
}
