import 'dart:convert';

import 'firebase_config_files_stub.dart'
    if (dart.library.io) 'firebase_config_files_io.dart';
import 'firebase_project_store.dart';

/// Client config for native Firebase or REST (same project).
class FirebaseProjectConfig {
  const FirebaseProjectConfig({
    required this.apiKey,
    required this.projectId,
    this.appId = '',
    this.messagingSenderId = '',
    this.authDomain = '',
    this.storageBucket = '',
    this.googleClientId = '',
    this.googleClientSecret = '',
    this.googleServerClientId = '',
  });

  final String apiKey;
  final String projectId;
  final String appId;
  final String messagingSenderId;
  final String authDomain;
  final String storageBucket;

  /// OAuth Desktop (or Web) client ID for Google Sign-In / loopback.
  final String googleClientId;
  final String googleClientSecret;
  final String googleServerClientId;

  bool get isUsable => apiKey.isNotEmpty && projectId.isNotEmpty;

  bool get hasGoogleClient => googleClientId.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'apiKey': apiKey,
    'projectId': projectId,
    if (appId.isNotEmpty) 'appId': appId,
    if (messagingSenderId.isNotEmpty) 'messagingSenderId': messagingSenderId,
    if (authDomain.isNotEmpty) 'authDomain': authDomain,
    if (storageBucket.isNotEmpty) 'storageBucket': storageBucket,
    if (googleClientId.isNotEmpty) 'googleClientId': googleClientId,
    if (googleClientSecret.isNotEmpty) 'googleClientSecret': googleClientSecret,
    if (googleServerClientId.isNotEmpty)
      'googleServerClientId': googleServerClientId,
  };

  FirebaseProjectConfig copyWith({
    String? apiKey,
    String? projectId,
    String? appId,
    String? messagingSenderId,
    String? authDomain,
    String? storageBucket,
    String? googleClientId,
    String? googleClientSecret,
    String? googleServerClientId,
  }) {
    return FirebaseProjectConfig(
      apiKey: apiKey ?? this.apiKey,
      projectId: projectId ?? this.projectId,
      appId: appId ?? this.appId,
      messagingSenderId: messagingSenderId ?? this.messagingSenderId,
      authDomain: authDomain ?? this.authDomain,
      storageBucket: storageBucket ?? this.storageBucket,
      googleClientId: googleClientId ?? this.googleClientId,
      googleClientSecret: googleClientSecret ?? this.googleClientSecret,
      googleServerClientId: googleServerClientId ?? this.googleServerClientId,
    );
  }

  FirebaseProjectConfig merge(FirebaseProjectConfig? other) {
    if (other == null) return this;
    return FirebaseProjectConfig(
      apiKey: _prefer(apiKey, other.apiKey),
      projectId: _prefer(projectId, other.projectId),
      appId: _prefer(appId, other.appId),
      messagingSenderId: _prefer(messagingSenderId, other.messagingSenderId),
      authDomain: _prefer(authDomain, other.authDomain),
      storageBucket: _prefer(storageBucket, other.storageBucket),
      googleClientId: _prefer(googleClientId, other.googleClientId),
      googleClientSecret: _prefer(googleClientSecret, other.googleClientSecret),
      googleServerClientId: _prefer(
        googleServerClientId,
        other.googleServerClientId,
      ),
    );
  }

  factory FirebaseProjectConfig.fromJson(Map<String, dynamic> json) {
    return FirebaseProjectConfig(
      apiKey: _string(json, const ['apiKey', 'api_key']),
      projectId: _string(json, const ['projectId', 'project_id']),
      appId: _string(json, const ['appId', 'app_id', 'mobilesdk_app_id']),
      messagingSenderId: _string(json, const [
        'messagingSenderId',
        'messaging_sender_id',
        'project_number',
      ]),
      authDomain: _string(json, const ['authDomain', 'auth_domain']),
      storageBucket: _string(json, const ['storageBucket', 'storage_bucket']),
      googleClientId: _string(json, const [
        'googleClientId',
        'google_client_id',
        'clientId',
        'client_id',
      ]),
      googleClientSecret: _string(json, const [
        'googleClientSecret',
        'google_client_secret',
        'clientSecret',
        'client_secret',
      ]),
      googleServerClientId: _string(json, const [
        'googleServerClientId',
        'google_server_client_id',
        'serverClientId',
        'server_client_id',
      ]),
    );
  }

  factory FirebaseProjectConfig.fromEnvironment() {
    return const FirebaseProjectConfig(
      apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
      projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
      appId: String.fromEnvironment('FIREBASE_APP_ID'),
      messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
      authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
      storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      googleClientId: String.fromEnvironment('GOOGLE_CLIENT_ID'),
      googleClientSecret: String.fromEnvironment('GOOGLE_CLIENT_SECRET'),
      googleServerClientId: String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
    );
  }

  static FirebaseProjectConfig? tryParse(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) return null;
    final jsonStart = trimmed.indexOf('{');
    if (jsonStart >= 0) {
      try {
        final decoded = jsonDecode(trimmed.substring(jsonStart));
        if (decoded is Map) {
          final parsed = FirebaseProjectConfig.fromJson(
            Map<String, dynamic>.from(decoded),
          );
          if (parsed.isUsable) return parsed;
        }
      } catch (_) {}
    }
    return parseLooseFirebaseConfig(trimmed);
  }
}

FirebaseProjectConfig? parseFirebaseOptionsDart(String source) {
  return parseLooseFirebaseConfig(source);
}

/// JSON, FirebaseOptions и JS `firebaseConfig` из Console (ключи без кавычек).
FirebaseProjectConfig? parseLooseFirebaseConfig(String source) {
  final block = _preferredOptionsBlock(source) ?? source;
  final parsed = FirebaseProjectConfig(
    apiKey: _firstNonEmpty([
      _dartField(block, 'apiKey'),
      _dartField(block, 'api_key'),
      _dartField(source, 'apiKey'),
    ]),
    projectId: _firstNonEmpty([
      _dartField(block, 'projectId'),
      _dartField(block, 'project_id'),
      _dartField(source, 'projectId'),
    ]),
    appId: _firstNonEmpty([
      _dartField(block, 'appId'),
      _dartField(block, 'app_id'),
    ]),
    messagingSenderId: _firstNonEmpty([
      _dartField(block, 'messagingSenderId'),
      _dartField(block, 'messaging_sender_id'),
    ]),
    authDomain: _firstNonEmpty([
      _dartField(block, 'authDomain'),
      _dartField(block, 'auth_domain'),
    ]),
    storageBucket: _firstNonEmpty([
      _dartField(block, 'storageBucket'),
      _dartField(block, 'storage_bucket'),
    ]),
    googleClientId: _firstNonEmpty([
      _dartField(block, 'googleClientId'),
      _dartField(block, 'iosClientId'),
      _dartField(source, 'iosClientId'),
    ]),
  );
  return parsed.isUsable ? parsed : null;
}

Future<FirebaseProjectConfig?> loadFirebaseProjectConfig({
  FirebaseProjectConfig? environment,
  Future<String?> Function(String path)? readFile,
  FirebaseProjectStore? store,
}) async {
  final env = environment ?? FirebaseProjectConfig.fromEnvironment();
  final reader = readFile ?? readFirebaseConfigFile;
  final stored = await (store ?? firebaseProjectStore).read();
  FirebaseProjectConfig? disk;
  for (final path in const [
    'firebase/client.json',
    'lib/firebase_options.dart',
  ]) {
    final raw = await reader(path);
    if (raw == null || raw.trim().isEmpty) continue;
    disk = FirebaseProjectConfig.tryParse(raw);
    if (disk != null) break;
  }
  final merged = (stored ?? const FirebaseProjectConfig(apiKey: '', projectId: ''))
      .merge(disk)
      .merge(env.isUsable ? env : null);
  return merged.isUsable ? merged : null;
}

String _prefer(String primary, String fallback) =>
    primary.isNotEmpty ? primary : fallback;

String _string(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;
    final text = '$value'.trim();
    if (text.isNotEmpty) return text;
  }
  return '';
}

String _dartField(String source, String name) {
  final pattern = RegExp("$name:\\s*['\"]([^'\"]+)['\"]");
  return pattern.firstMatch(source)?.group(1) ?? '';
}

String _firstNonEmpty(List<String> values) {
  for (final value in values) {
    if (value.isNotEmpty) return value;
  }
  return '';
}

String? _preferredOptionsBlock(String source) {
  for (final platform in const ['windows', 'web', 'android', 'ios', 'macos']) {
    final match = RegExp(
      'FirebaseOptions $platform\\s*=\\s*FirebaseOptions\\(([\\s\\S]*?)\\);',
    ).firstMatch(source);
    if (match != null) return match.group(1);
  }
  final first = RegExp(
    'FirebaseOptions\\(([\\s\\S]*?)\\)',
  ).firstMatch(source);
  return first?.group(1);
}
