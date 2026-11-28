/// Web: no filesystem. Snapshot persistence goes through [LocalSnapshotStore].
abstract final class AlmanacFs {
  static Future<String> appDocJoin(String name) async => name;

  static Future<bool> exists(String path) async => false;

  static Future<String?> read(String path) async => null;

  static Future<void> write(String path, String contents) async {}

  static Future<void> delete(String path) async {}

  static Future<void> rename(String path, String newPath) async {}
}
