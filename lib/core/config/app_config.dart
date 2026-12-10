/// Конфигурация приложения и удалённого бэкенда.
///
/// Значения можно передать через `--dart-define`:
/// `--dart-define=SERVER_URL=https://your-server.example`
/// `--dart-define=SEED_DEMO_DATA=false` — чистый старт без demo-событий.
class AppConfig {
  const AppConfig({
    required this.serverUrl,
    required this.enableRemoteSync,
    required this.pushDeviceToken,
    required this.seedDemoData,
  });

  final String serverUrl;
  final bool enableRemoteSync;

  /// Optional FCM token from `--dart-define=PUSH_DEVICE_TOKEN=...`
  final String pushDeviceToken;
  final bool seedDemoData;

  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      serverUrl: String.fromEnvironment('SERVER_URL'),
      enableRemoteSync: bool.fromEnvironment(
        'ENABLE_REMOTE_SYNC',
        defaultValue: false,
      ),
      pushDeviceToken: String.fromEnvironment('PUSH_DEVICE_TOKEN'),
      seedDemoData: bool.fromEnvironment(
        'SEED_DEMO_DATA',
        defaultValue: false,
      ),
    );
  }

  bool get hasServer => serverUrl.isNotEmpty;
}
