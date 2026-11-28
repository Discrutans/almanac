import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

Uri googleAuthorizationUrl({
  required String clientId,
  required String redirectUri,
  required String state,
  required String codeChallenge,
  String scope = 'openid email profile',
}) {
  return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
    'client_id': clientId,
    'redirect_uri': redirectUri,
    'response_type': 'code',
    'scope': scope,
    'state': state,
    'code_challenge': codeChallenge,
    'code_challenge_method': 'S256',
    'prompt': 'select_account',
  });
}

String randomUrlSafe(int length, {Random? random}) {
  final rng = random ?? Random.secure();
  const chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
  return String.fromCharCodes(
    Iterable.generate(length, (_) => chars.codeUnitAt(rng.nextInt(chars.length))),
  );
}

String pkceChallenge(String verifier) {
  final digest = sha256.convert(utf8.encode(verifier)).bytes;
  return base64Url.encode(digest).replaceAll('=', '');
}

Map<String, String> googleTokenRequest({
  required String clientId,
  required String code,
  required String redirectUri,
  required String codeVerifier,
  String? clientSecret,
}) {
  return {
    'client_id': clientId,
    'code': code,
    'redirect_uri': redirectUri,
    'grant_type': 'authorization_code',
    'code_verifier': codeVerifier,
    if (clientSecret != null && clientSecret.isNotEmpty)
      'client_secret': clientSecret,
  };
}
