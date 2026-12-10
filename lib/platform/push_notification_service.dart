import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../cloud/firebase_bootstrap.dart';
import '../core/config/app_config.dart';
import '../notifications/event_reminder_service.dart';
import 'platform_types.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// FCM, если Firebase поднят; иначе no-op (тесты и сборки без конфига).
abstract final class PushNotificationService {
  static PushNotificationService? _instance;

  static PushNotificationService get instance =>
      _instance ??= (!kIsWeb && isFirebaseAppReady())
      ? _FirebasePushNotificationService()
      : _DefaultPushNotificationService();

  Future<void> initialize();

  Future<String?> currentToken({
    required AppConfig config,
    required PlatformConfig platformConfig,
  });

  void listen(void Function(String payload) onMessage);

  void listenTokenRefresh(void Function(String token) onToken);
}

final class _DefaultPushNotificationService implements PushNotificationService {
  final _listeners = <void Function(String payload)>{};

  @override
  Future<void> initialize() async {
    if (kDebugMode) {
      debugPrint('PushNotificationService: scaffold ready (no FCM SDK)');
    }
  }

  @override
  Future<String?> currentToken({
    required AppConfig config,
    required PlatformConfig platformConfig,
  }) async {
    if (config.pushDeviceToken.isNotEmpty) return config.pushDeviceToken;
    if (platformConfig.pushToken.isNotEmpty) return platformConfig.pushToken;
    if (platformConfig.deviceId.isNotEmpty) return platformConfig.deviceId;
    return platformConfig.apiKey.isNotEmpty ? platformConfig.apiKey : null;
  }

  @override
  void listen(void Function(String payload) onMessage) {
    _listeners.add(onMessage);
  }

  @override
  void listenTokenRefresh(void Function(String token) onToken) {}
}

final class _FirebasePushNotificationService
    implements PushNotificationService {
  final _listeners = <void Function(String payload)>{};

  @override
  Future<void> initialize() async {
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    FirebaseMessaging.onMessage.listen(_refresh);
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    final initial = await messaging.getInitialMessage();
    if (initial != null) _open(initial);
  }

  @override
  Future<String?> currentToken({
    required AppConfig config,
    required PlatformConfig platformConfig,
  }) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) return token;
    } catch (_) {}
    if (config.pushDeviceToken.isNotEmpty) return config.pushDeviceToken;
    if (platformConfig.pushToken.isNotEmpty) return platformConfig.pushToken;
    return null;
  }

  @override
  void listen(void Function(String payload) onMessage) {
    _listeners.add(onMessage);
  }

  @override
  void listenTokenRefresh(void Function(String token) onToken) {
    FirebaseMessaging.instance.onTokenRefresh.listen(onToken);
  }

  void _refresh(RemoteMessage message) {
    final eventId = '${message.data['eventId'] ?? ''}';
    for (final listener in _listeners) {
      listener(eventId);
    }
  }

  void _open(RemoteMessage message) {
    final eventId = '${message.data['eventId'] ?? ''}';
    if (eventId.isNotEmpty) {
      EventReminderService.pendingEventId.value = eventId;
    }
    for (final listener in _listeners) {
      listener(eventId);
    }
  }
}
