#ifndef FLUTTER_PLUGIN_CLOUD_FIRESTORE_PLUGIN_C_API_H_
#define FLUTTER_PLUGIN_CLOUD_FIRESTORE_PLUGIN_C_API_H_

#include <flutter_plugin_registrar.h>

#if defined(__cplusplus)
extern "C" {
#endif

void CloudFirestorePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);

#if defined(__cplusplus)
}
#endif

#endif
