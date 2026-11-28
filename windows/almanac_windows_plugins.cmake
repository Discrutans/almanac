# Firebase C++ desktop libs are built with a newer MSVC STL than Flutter's
# Windows toolchain (LNK2001: _Avx2WmemEnabled / __std_find_first_of_trivial_pos_1).
# Skip those plugins here; Dart still compiles, native init no-ops, RestSpaceCloud talks to the same Firebase project.
# Keep this file in sync with the foreach in flutter/generated_plugins.cmake.

set(_almanac_skip_firebase
  cloud_firestore
  firebase_auth
  firebase_core
  firebase_storage
  firebase_messaging
)

set(FLUTTER_PLUGIN_LIST "")
set(FLUTTER_FFI_PLUGIN_LIST "")
set(_almanac_plugin_mode "")
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/flutter/generated_plugins.cmake" _almanac_plugin_lines)
foreach(_line IN LISTS _almanac_plugin_lines)
  string(STRIP "${_line}" _line)
  if(_line MATCHES "^list\\(APPEND FLUTTER_PLUGIN_LIST")
    set(_almanac_plugin_mode "plugins")
  elseif(_line MATCHES "^list\\(APPEND FLUTTER_FFI_PLUGIN_LIST")
    set(_almanac_plugin_mode "ffi")
  elseif(_line STREQUAL ")")
    set(_almanac_plugin_mode "")
  elseif(_almanac_plugin_mode STREQUAL "plugins" AND NOT _line STREQUAL "")
    list(APPEND FLUTTER_PLUGIN_LIST "${_line}")
  elseif(_almanac_plugin_mode STREQUAL "ffi" AND NOT _line STREQUAL "")
    list(APPEND FLUTTER_FFI_PLUGIN_LIST "${_line}")
  endif()
endforeach()

list(REMOVE_ITEM FLUTTER_PLUGIN_LIST ${_almanac_skip_firebase})
list(REMOVE_ITEM FLUTTER_FFI_PLUGIN_LIST ${_almanac_skip_firebase})

set(PLUGIN_BUNDLED_LIBRARIES)

foreach(plugin ${FLUTTER_PLUGIN_LIST})
  add_subdirectory(flutter/ephemeral/.plugin_symlinks/${plugin}/windows plugins/${plugin})
  target_link_libraries(${BINARY_NAME} PRIVATE ${plugin}_plugin)
  list(APPEND PLUGIN_BUNDLED_LIBRARIES $<TARGET_FILE:${plugin}_plugin>)
  list(APPEND PLUGIN_BUNDLED_LIBRARIES ${${plugin}_bundled_libraries})
endforeach(plugin)

foreach(ffi_plugin ${FLUTTER_FFI_PLUGIN_LIST})
  add_subdirectory(flutter/ephemeral/.plugin_symlinks/${ffi_plugin}/windows plugins/${ffi_plugin})
  list(APPEND PLUGIN_BUNDLED_LIBRARIES ${${ffi_plugin}_bundled_libraries})
endforeach(ffi_plugin)
