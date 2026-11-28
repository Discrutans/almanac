import 'package:google_sign_in/google_sign_in.dart';

import '../core/localization/app_localizations.dart';

/// Owner Google Sign-In failures that must not dump [GoogleSignInException].
enum GoogleOwnerSignInIssue { canceled, notConfigured, accountReauth, failed }

final _reauthPattern = RegExp(
  r'\[16\]|reauth failed|account reauth',
  caseSensitive: false,
);

final _missingServerClientPattern = RegExp(
  r'serverClientId must be provided|CredentialManager requires a serverClientId|'
  r'missing_server_client_id|clientConfigurationError',
  caseSensitive: false,
);

GoogleOwnerSignInIssue? classifyGoogleSignInError(Object error) {
  if (error is GoogleSignInException) {
    return _classifyException(error);
  }
  final text = error.toString();
  if (_reauthPattern.hasMatch(text)) return GoogleOwnerSignInIssue.accountReauth;
  if (_missingServerClientPattern.hasMatch(text)) {
    return GoogleOwnerSignInIssue.notConfigured;
  }
  if (text.contains('GoogleSignInException')) {
    return GoogleOwnerSignInIssue.failed;
  }
  return null;
}

String googleOwnerSignInMessage(
  AppLocalizations l10n,
  GoogleOwnerSignInIssue issue,
) {
  switch (issue) {
    case GoogleOwnerSignInIssue.canceled:
      return l10n.googleSignInCanceled;
    case GoogleOwnerSignInIssue.notConfigured:
      return l10n.googleSignInNotConfigured;
    case GoogleOwnerSignInIssue.accountReauth:
      return l10n.googleSignInAccountReauth;
    case GoogleOwnerSignInIssue.failed:
      return l10n.googleSignInFailed;
  }
}

GoogleOwnerSignInIssue _classifyException(GoogleSignInException error) {
  final blob = _exceptionBlob(error);
  final reauth = _reauthPattern.hasMatch(blob);
  switch (error.code) {
    case GoogleSignInExceptionCode.canceled:
    case GoogleSignInExceptionCode.interrupted:
      return reauth
          ? GoogleOwnerSignInIssue.accountReauth
          : GoogleOwnerSignInIssue.canceled;
    case GoogleSignInExceptionCode.clientConfigurationError:
    case GoogleSignInExceptionCode.providerConfigurationError:
      return GoogleOwnerSignInIssue.notConfigured;
    case GoogleSignInExceptionCode.unknownError:
    case GoogleSignInExceptionCode.uiUnavailable:
    case GoogleSignInExceptionCode.userMismatch:
      if (reauth) return GoogleOwnerSignInIssue.accountReauth;
      if (_missingServerClientPattern.hasMatch(blob)) {
        return GoogleOwnerSignInIssue.notConfigured;
      }
      return GoogleOwnerSignInIssue.failed;
  }
}

String _exceptionBlob(GoogleSignInException error) {
  return '${error.code} ${error.description ?? ''} ${error.details ?? ''}';
}
