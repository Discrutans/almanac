import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_project_config.dart';
import 'firebase_project_store.dart';
import 'rest_space_cloud.dart';

var _ready = false;
var _attempted = false;
FirebaseProjectConfig? _projectConfig;

bool isFirebaseAppReady() => _ready;

FirebaseProjectConfig? currentFirebaseProjectConfig() => _projectConfig;

bool isFirebaseRestConfigured() => _projectConfig?.isUsable == true;

/// Native SDK or REST with apiKey+projectId. Memory is not ready.
bool isRemoteSpaceCloudReady() =>
    isFirebaseAppReady() || isFirebaseRestConfigured();

bool get needsWindowsGoogleClient {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.windows;
}

bool canCreateSharedPlace() {
  if (!isRemoteSpaceCloudReady()) return false;
  if (needsWindowsGoogleClient &&
      currentFirebaseProjectConfig()?.hasGoogleClient != true) {
    return false;
  }
  return true;
}

/// Web OAuth client for native Google Sign-In. Empty → Android plugin reads
/// `default_web_client_id` from google-services.json. Never the Desktop id.
String? nativeGoogleServerClientId() {
  final fromConfig =
      currentFirebaseProjectConfig()?.googleServerClientId.trim() ?? '';
  if (fromConfig.isNotEmpty) return fromConfig;
  const fromEnv = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  final trimmed = fromEnv.trim();
  return trimmed.isEmpty ? null : trimmed;
}

FirebaseOptions? firebaseOptionsFromConfig(FirebaseProjectConfig? config) {
  if (config == null || !config.isUsable || config.appId.isEmpty) return null;
  return FirebaseOptions(
    apiKey: config.apiKey,
    appId: config.appId,
    messagingSenderId: config.messagingSenderId.isEmpty
        ? '0'
        : config.messagingSenderId,
    projectId: config.projectId,
    authDomain: config.authDomain.isEmpty ? null : config.authDomain,
    storageBucket: config.storageBucket.isEmpty ? null : config.storageBucket,
    iosClientId: config.googleClientId.isEmpty ? null : config.googleClientId,
  );
}

/// Пытается поднять native Firebase. Нет плагина / конфига — false, без исключения.
/// Windows C++ SDK не линкуется (stubs); при apiKey+projectId дальше идёт REST.
Future<bool> initializeFirebaseIfAvailable() async {
  if (_attempted) return _ready;
  _attempted = true;
  _projectConfig = await loadFirebaseProjectConfig();
  await _tryNativeInit(allowDefaultApp: true);
  return _ready;
}

/// Записать конфиг и включить REST сразу, даже если bootstrap уже бегал.
Future<void> applyFirebaseProjectConfig(
  FirebaseProjectConfig? config, {
  FirebaseProjectStore? store,
}) async {
  if (store != null) firebaseProjectStore = store;
  final target = firebaseProjectStore;
  if (config == null || !config.isUsable) {
    await target.clear();
    _projectConfig = null;
  } else {
    await target.write(config);
    _projectConfig = config;
  }
  RestSpaceCloud.resetShared();
  _attempted = true;
  if (!_ready && _projectConfig?.isUsable == true) {
    await _tryNativeInit(allowDefaultApp: false);
  }
}

Future<void> _tryNativeInit({required bool allowDefaultApp}) async {
  try {
    final options = firebaseOptionsFromConfig(_projectConfig);
    if (options == null && !allowDefaultApp) {
      return;
    }
    if (Firebase.apps.isNotEmpty) {
      _ready = true;
      return;
    }
    if (options != null && !firebaseNativeInitAllowed(appId: options.appId)) {
      return;
    }
    if (options != null) {
      await Firebase.initializeApp(options: options);
    } else {
      await Firebase.initializeApp();
    }
    _ready = Firebase.apps.isNotEmpty;
  } catch (error, stack) {
    _ready = false;
    if (kDebugMode) {
      debugPrint('Firebase init skipped: $error\n$stack');
    }
  }
}

/// Web SDK accepts only a web app id. Android and iOS ids stay on REST,
/// the same Firestore project the phone uses.
@visibleForTesting
bool firebaseNativeInitAllowed({required String appId, bool? web}) {
  final onWeb = web ?? kIsWeb;
  if (!onWeb) return appId.isNotEmpty;
  return appId.contains(':web:');
}

@visibleForTesting
void resetFirebaseBootstrapForTest({FirebaseProjectStore? store}) {
  _ready = false;
  _attempted = false;
  _projectConfig = null;
  firebaseProjectStore = store ?? MemoryFirebaseProjectStore();
  RestSpaceCloud.resetShared();
}

@visibleForTesting
void setFirebaseProjectConfigForTest(FirebaseProjectConfig? config) {
  _projectConfig = config;
}

@visibleForTesting
void setFirebaseProjectStoreForTest(FirebaseProjectStore store) {
  firebaseProjectStore = store;
}
