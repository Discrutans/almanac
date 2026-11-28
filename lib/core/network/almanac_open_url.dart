export 'almanac_open_url_io.dart'
    if (dart.library.html) 'almanac_open_url_web.dart'
    if (dart.library.js_interop) 'almanac_open_url_web.dart';
