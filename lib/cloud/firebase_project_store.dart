import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'firebase_project_config.dart';

FirebaseProjectStore firebaseProjectStore = SecureFirebaseProjectStore();

abstract interface class FirebaseProjectStore {
  Future<FirebaseProjectConfig?> read();

  Future<void> write(FirebaseProjectConfig config);

  Future<void> clear();
}

class MemoryFirebaseProjectStore implements FirebaseProjectStore {
  FirebaseProjectConfig? value;

  @override
  Future<FirebaseProjectConfig?> read() async => value;

  @override
  Future<void> write(FirebaseProjectConfig config) async {
    value = config;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class SecureFirebaseProjectStore implements FirebaseProjectStore {
  SecureFirebaseProjectStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const key = 'almanac.firebase.project';
  final FlutterSecureStorage _storage;

  @override
  Future<FirebaseProjectConfig?> read() async {
    try {
      final raw = await _storage.read(key: key);
      if (raw == null || raw.isEmpty) return null;
      return FirebaseProjectConfig.tryParse(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(FirebaseProjectConfig config) async {
    try {
      await _storage.write(key: key, value: jsonEncode(config.toJson()));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }
}
