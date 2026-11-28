import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_project_config.dart';
import 'google_desktop_sign_in_stub.dart'
    if (dart.library.io) 'google_desktop_sign_in_io.dart';

typedef GoogleIdTokenSource = Future<String> Function();

Future<String> obtainGoogleIdToken(FirebaseProjectConfig config) async {
  try {
    await GoogleSignIn.instance.initialize(
      clientId: config.googleClientId.isEmpty ? null : config.googleClientId,
      serverClientId: config.googleServerClientId.isEmpty
          ? null
          : config.googleServerClientId,
    );
    if (GoogleSignIn.instance.supportsAuthenticate()) {
      final user = await GoogleSignIn.instance.authenticate();
      final idToken = user.authentication.idToken;
      if (idToken != null && idToken.isNotEmpty) return idToken;
    }
  } catch (_) {}
  return googleDesktopSignIn(config);
}
