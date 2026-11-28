enum SpaceCloudTransport { native, rest, memory }

/// Native Firebase when the C++/mobile SDK is up; otherwise REST to the same
/// project; otherwise in-memory (CI / no config).
SpaceCloudTransport selectSpaceCloudTransport({
  required bool nativeReady,
  required bool restConfigured,
}) {
  if (nativeReady) return SpaceCloudTransport.native;
  if (restConfigured) return SpaceCloudTransport.rest;
  return SpaceCloudTransport.memory;
}
