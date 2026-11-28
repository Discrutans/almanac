import 'package:open_filex/open_filex.dart';

abstract final class AlmanacOpenLocalFile {
  static Future<bool> open(String path) async {
    if (path.isEmpty) return false;
    final result = await OpenFilex.open(path);
    return result.type == ResultType.done;
  }
}
