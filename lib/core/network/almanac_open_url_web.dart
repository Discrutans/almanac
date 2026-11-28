import 'package:web/web.dart' as web;

/// Opens a link in a new browser tab.
abstract final class AlmanacOpenUrl {
  static Future<bool> open(Uri uri) async {
    try {
      web.window.open(uri.toString(), '_blank');
      return true;
    } catch (_) {
      return false;
    }
  }
}
