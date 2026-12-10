import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'cloud/firebase_bootstrap.dart';
import 'core/config/app_config.dart';
import 'core/debug/agent_debug_log.dart';
import 'core/error/almanac_error_guard.dart';
import 'data/local/local_data_store.dart';
import 'notifications/event_reminder_service.dart';
import 'platform/high_refresh_rate.dart';
import 'platform/push_notification_service.dart';
import 'state/app_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }
  installAlmanacErrorGuards();
  await initializeFirebaseIfAvailable();
  if (isFirebaseAppReady() && !kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }
  await HighRefreshRate.configure();

  final config = AppConfig.fromEnvironment();

  final store = await LocalDataStore.open(seedDemoData: config.seedDemoData);
  store.bindPersistence();
  // #region agent log
  agentDebugLog(
    hypothesisId: 'E',
    location: 'main.dart:main',
    message: 'app bootstrap after store',
    data: {
      'kIsWeb': kIsWeb,
      'seedDemoData': config.seedDemoData,
      'snapshotStore': store.snapshotStore != null,
    },
  );
  // #endregion
  await EventReminderService.instance.initialize();
  await EventReminderService.instance.syncUpcomingFromRepository(
    eventRepository: store.eventRepository,
    profileIds: store.profileRepository
        .getAll()
        .map((profile) => profile.id)
        .where(
          (id) => store.platformConfigRepository
              .getOrCreateConfig(profileId: id)
              .notificationsEnabled,
        ),
  );

  runApp(
    ProviderScope(
      overrides: [localDataStoreProvider.overrideWithValue(store)],
      child: const AlmanacApp(),
    ),
  );
}
