export 'almanac_local_image_io.dart'
    if (dart.library.html) 'almanac_local_image_web.dart'
    if (dart.library.js_interop) 'almanac_local_image_web.dart';
