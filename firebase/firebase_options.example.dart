// Copy to lib/firebase_options.dart via `flutterfire configure` (gitignored).
// Windows uses the same project; native C++ Firestore is not linked.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => windows;

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'replace-me',
    appId: '1:0:windows:replace-me',
    messagingSenderId: '0',
    projectId: 'your-almanac-project',
    authDomain: 'your-almanac-project.firebaseapp.com',
    storageBucket: 'your-almanac-project.appspot.com',
  );
}
