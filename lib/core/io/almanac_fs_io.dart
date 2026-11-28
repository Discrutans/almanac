import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// File helpers for VM / mobile. Web uses [almanac_fs_web.dart].
abstract final class AlmanacFs {
  static Future<String> appDocJoin(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, name);
  }

  static Future<bool> exists(String path) => File(path).exists();

  static Future<String?> read(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  static Future<void> write(String path, String contents) {
    return File(path).writeAsString(contents);
  }

  static Future<void> delete(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  static Future<void> rename(String path, String newPath) async {
    final file = File(path);
    if (await file.exists()) await file.rename(newPath);
  }
}
