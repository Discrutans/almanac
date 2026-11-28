import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.discrutans.almanac/signing');

/// SHA-1 of the running APK signing cert, Firebase fingerprint format.
/// Null off Android or if the plugin is missing (tests).
Future<String?> appSigningSha1() async {
  if (kIsWeb) return null;
  if (defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final value = await _channel.invokeMethod<String>('sha1');
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  } catch (_) {
    return null;
  }
}
