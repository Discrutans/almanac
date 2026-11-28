import '../../platform/server_url.dart';

/// Parsed incoming link to a session (HTTPS or custom scheme).
class SessionDeepLink {
  const SessionDeepLink({required this.token, this.serverOrigin});

  final String token;
  final String? serverOrigin;
}

/// Extracts session token and optional server origin from a URI.
SessionDeepLink? parseSessionDeepLink(Uri uri) {
  String? serverFromQuery = uri.queryParameters['server'];
  if (serverFromQuery != null && serverFromQuery.isNotEmpty) {
    serverFromQuery = normalizeServerUrl(Uri.decodeComponent(serverFromQuery));
  }

  if (uri.scheme == 'almanac' && uri.host == 'join') {
    final token = uri.pathSegments.isNotEmpty
        ? uri.pathSegments.first
        : uri.path.replaceFirst('/', '').split('/').firstOrNull;
    if (token == null || token.isEmpty) return null;
    return SessionDeepLink(token: token, serverOrigin: serverFromQuery);
  }

  final segments = uri.pathSegments;
  if (segments.isEmpty) return null;

  String? token;
  if (segments.length >= 2 &&
      (segments.first == 'join' ||
          segments.first == 'book' ||
          segments.first == 'plan')) {
    token = segments[1];
  } else if (segments.length == 1 &&
      segments.first == 'join' &&
      uri.queryParameters['token'] != null) {
    token = uri.queryParameters['token'];
  }

  if (token == null || token.isEmpty) return null;

  String? serverOrigin = serverFromQuery;
  if (serverOrigin == null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty) {
    serverOrigin = normalizeServerUrl('${uri.scheme}://${uri.authority}');
  }

  return SessionDeepLink(token: token, serverOrigin: serverOrigin);
}

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
