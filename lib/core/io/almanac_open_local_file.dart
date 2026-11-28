export 'almanac_open_local_file_io.dart'
    if (dart.library.html) 'almanac_open_local_file_web.dart'
    if (dart.library.js_interop) 'almanac_open_local_file_web.dart';
