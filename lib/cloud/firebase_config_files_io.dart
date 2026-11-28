import 'dart:io';

import 'package:path/path.dart' as p;

Future<String?> readFirebaseConfigFile(String relativePath) async {
  final candidates = <String>[
    p.join(Directory.current.path, relativePath),
    p.join(p.dirname(Platform.resolvedExecutable), relativePath),
    p.join(p.dirname(Platform.resolvedExecutable), p.basename(relativePath)),
  ];
  for (final path in candidates) {
    final file = File(path);
    if (await file.exists()) {
      return file.readAsString();
    }
  }
  return null;
}
