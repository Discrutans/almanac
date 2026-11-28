import 'package:web/web.dart' as web;

import '../../core/debug/agent_debug_log.dart';

/// Browser persistence for the encoded snapshot (GitHub Pages / Flutter web).
final class LocalSnapshotStore {
  LocalSnapshotStore._();

  static const _key = 'almanac_snapshot';

  static Future<LocalSnapshotStore> openDefault() async {
    // #region agent log
    agentDebugLog(
      hypothesisId: 'A',
      location: 'local_snapshot_store_web.dart:openDefault',
      message: 'web snapshot store opened',
      data: {'backend': 'localStorage', 'key': _key},
    );
    // #endregion
    return LocalSnapshotStore._();
  }

  String? loadSnapshotJson() {
    try {
      final value = web.window.localStorage.getItem(_key);
      // #region agent log
      agentDebugLog(
        hypothesisId: 'A',
        location: 'local_snapshot_store_web.dart:loadSnapshotJson',
        message: 'web snapshot loaded',
        data: {'hit': value != null, 'bytes': value?.length ?? 0},
      );
      // #endregion
      return value;
    } catch (error) {
      // #region agent log
      agentDebugLog(
        hypothesisId: 'A',
        location: 'local_snapshot_store_web.dart:loadSnapshotJson',
        message: 'web snapshot load failed',
        data: {'error': error.toString()},
      );
      // #endregion
      return null;
    }
  }

  bool saveSnapshotJson(String json) {
    try {
      web.window.localStorage.setItem(_key, json);
      // #region agent log
      agentDebugLog(
        hypothesisId: 'A',
        location: 'local_snapshot_store_web.dart:saveSnapshotJson',
        message: 'web snapshot saved',
        data: {'bytes': json.length},
      );
      // #endregion
      return true;
    } catch (error) {
      // #region agent log
      agentDebugLog(
        hypothesisId: 'A',
        location: 'local_snapshot_store_web.dart:saveSnapshotJson',
        message: 'web snapshot save failed',
        data: {'error': error.toString()},
      );
      // #endregion
      return false;
    }
  }

  void dispose() {}
}
