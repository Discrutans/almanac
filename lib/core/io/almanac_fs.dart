export 'almanac_fs_io.dart'
    if (dart.library.html) 'almanac_fs_web.dart'
    if (dart.library.js_interop) 'almanac_fs_web.dart';
