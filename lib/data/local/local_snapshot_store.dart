export 'local_snapshot_store_io.dart'
    if (dart.library.html) 'local_snapshot_store_web.dart'
    if (dart.library.js_interop) 'local_snapshot_store_web.dart';
