import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Opens an https link in the system browser without `url_launcher`.
///
/// That plugin compiles Kotlin from pub-cache on C: while the app lives on D:,
/// and Kotlin incremental caches then fail (`different roots`).
abstract final class AlmanacOpenUrl {
  static const _channel = MethodChannel('com.discrutans.almanac/open_url');

  static Future<bool> open(Uri uri) async {
    if (kIsWeb) return false;
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', [
          '/c',
          'start',
          '',
          uri.toString(),
        ], runInShell: true);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [uri.toString()]);
        return true;
      }
      if (Platform.isLinux) {
        await Process.start('xdg-open', [uri.toString()]);
        return true;
      }
      if (Platform.isAndroid || Platform.isIOS) {
        final opened = await _channel.invokeMethod<bool>(
          'open',
          uri.toString(),
        );
        return opened == true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }
}
