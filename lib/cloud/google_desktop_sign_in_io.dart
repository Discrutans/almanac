import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'firebase_project_config.dart';
import 'google_desktop_auth.dart';

Future<String> googleDesktopSignIn(
  FirebaseProjectConfig config, {
  http.Client? httpClient,
  Future<void> Function(Uri url)? openUrl,
  Duration timeout = const Duration(minutes: 3),
}) async {
  final clientId = config.googleClientId;
  if (clientId.isEmpty) {
    throw StateError(
      'Google Sign-In on desktop needs googleClientId (OAuth Desktop client)',
    );
  }
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final redirectUri = 'http://127.0.0.1:${server.port}';
  final state = randomUrlSafe(24);
  final verifier = randomUrlSafe(64);
  final url = googleAuthorizationUrl(
    clientId: clientId,
    redirectUri: redirectUri,
    state: state,
    codeChallenge: pkceChallenge(verifier),
  );
  try {
    await (openUrl ?? _openUrl)(url);
    final request = await server.first.timeout(timeout);
    final params = request.uri.queryParameters;
    final html = params['code'] != null && params['state'] == state
        ? '<html><body>Almanac: можно закрыть окно.</body></html>'
        : '<html><body>Almanac: вход не завершён.</body></html>';
    request.response
      ..statusCode = 200
      ..headers.contentType = ContentType.html
      ..write(html);
    await request.response.close();
    final error = params['error'];
    if (error != null && error.isNotEmpty) {
      throw StateError('Google Sign-In: $error');
    }
    if (params['state'] != state) {
      throw StateError('Google Sign-In: bad state');
    }
    final code = params['code'];
    if (code == null || code.isEmpty) {
      throw StateError('Google Sign-In did not return a code');
    }
    return _exchangeCode(
      config: config,
      code: code,
      redirectUri: redirectUri,
      verifier: verifier,
      httpClient: httpClient,
    );
  } finally {
    await server.close(force: true);
  }
}

Future<String> _exchangeCode({
  required FirebaseProjectConfig config,
  required String code,
  required String redirectUri,
  required String verifier,
  http.Client? httpClient,
}) async {
  final client = httpClient ?? http.Client();
  final owned = httpClient == null;
  try {
    final response = await client.post(
      Uri.parse('https://oauth2.googleapis.com/token'),
      headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
      body: googleTokenRequest(
        clientId: config.googleClientId,
        clientSecret: config.googleClientSecret,
        code: code,
        redirectUri: redirectUri,
        codeVerifier: verifier,
      ),
    );
    if (response.statusCode >= 400) {
      throw StateError('Google token exchange failed: ${response.body}');
    }
    final decoded = jsonDecode(response.body);
    final map = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : const <String, dynamic>{};
    final idToken = map['id_token'] as String? ?? '';
    if (idToken.isEmpty) {
      throw StateError('Google Sign-In did not return an id token');
    }
    return idToken;
  } finally {
    if (owned) client.close();
  }
}

Future<void> _openUrl(Uri url) async {
  if (Platform.isWindows) {
    final result = await Process.run('cmd', ['/c', 'start', '', url.toString()]);
    if (result.exitCode != 0) {
      throw StateError('Could not open Google Sign-In');
    }
    return;
  }
  if (Platform.isMacOS) {
    await Process.run('open', [url.toString()]);
    return;
  }
  await Process.run('xdg-open', [url.toString()]);
}
