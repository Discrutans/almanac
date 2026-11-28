import '../data/profiles/profile_kind.dart';
import 'firebase_bootstrap.dart';
import 'firebase_project_config.dart';

const spaceInviteHost = 'space';
const spaceInviteScheme = 'almanac';

class SpaceInvite {
  const SpaceInvite({
    required this.code,
    this.kind = ProfileKind.collaborative,
    this.name,
    this.apiKey = '',
    this.projectId = '',
  });

  final String code;
  final ProfileKind kind;
  final String? name;
  final String apiKey;
  final String projectId;

  bool get hasProject => apiKey.isNotEmpty && projectId.isNotEmpty;

  FirebaseProjectConfig? get projectConfig => !hasProject
      ? null
      : FirebaseProjectConfig(apiKey: apiKey, projectId: projectId);
}

String encodeSpaceInvite(SpaceInvite invite) {
  final config = currentFirebaseProjectConfig();
  final apiKey = invite.apiKey.isNotEmpty
      ? invite.apiKey
      : (config?.apiKey ?? '');
  final projectId = invite.projectId.isNotEmpty
      ? invite.projectId
      : (config?.projectId ?? '');
  return Uri(
    scheme: spaceInviteScheme,
    host: spaceInviteHost,
    queryParameters: {
      'code': invite.code,
      'kind': invite.kind.name,
      if (invite.name != null && invite.name!.trim().isNotEmpty)
        'name': invite.name!.trim(),
      if (apiKey.isNotEmpty) 'apiKey': apiKey,
      if (projectId.isNotEmpty) 'projectId': projectId,
    },
  ).toString();
}

SpaceInvite? parseSpaceInvite(Uri uri) {
  if (uri.scheme != spaceInviteScheme) {
    final segments = uri.pathSegments;
    final isSpacePath =
        segments.isNotEmpty &&
        (segments.first == 'space' || segments.first == 'join-space');
    if (!isSpacePath && uri.host != spaceInviteHost) return null;
  } else if (uri.host != spaceInviteHost && uri.host != 'join') {
    if (uri.pathSegments.isEmpty || uri.pathSegments.first != 'space') {
      return null;
    }
  }

  return _inviteFromQuery(
    uri.queryParameters['code'] ?? uri.queryParameters['invite'],
    uri.queryParameters['kind'],
    uri.queryParameters['name'],
    uri.queryParameters['apiKey'] ?? uri.queryParameters['api_key'],
    uri.queryParameters['projectId'] ?? uri.queryParameters['project_id'],
  );
}

/// Разбор вставки из поля: целиком ссылка, «битый» URL с пробелами в имени или только код.
SpaceInvite? parseSpaceInviteText(String raw) {
  var text = raw.trim().replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '');
  if (text.length >= 2) {
    final first = text[0];
    final last = text[text.length - 1];
    if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
      text = text.substring(1, text.length - 1).trim();
    }
  }
  if (text.isEmpty) return null;

  final uri = Uri.tryParse(text);
  if (uri != null) {
    final parsed = parseSpaceInvite(uri);
    if (parsed != null) return parsed;
  }

  final code = _queryValue(text, 'code') ?? _queryValue(text, 'invite');
  if (code != null) {
    return _inviteFromQuery(
      code,
      _queryValue(text, 'kind'),
      _queryValue(text, 'name'),
      _queryValue(text, 'apiKey') ?? _queryValue(text, 'api_key'),
      _queryValue(text, 'projectId') ?? _queryValue(text, 'project_id'),
    );
  }

  if (RegExp(r'^[A-Za-z0-9_-]{6,32}$').hasMatch(text)) {
    return SpaceInvite(code: text);
  }
  return null;
}

SpaceInvite? _inviteFromQuery(
  String? rawCode,
  String? kindName,
  String? rawName,
  String? rawApiKey,
  String? rawProjectId,
) {
  final code = (rawCode ?? '').trim();
  if (code.isEmpty) return null;
  final kind = profileKindFromName(
    kindName,
    fallback: ProfileKind.collaborative,
  );
  if (kind == ProfileKind.personal) return null;
  final name = rawName?.trim();
  return SpaceInvite(
    code: code,
    kind: kind,
    name: name == null || name.isEmpty ? null : name,
    apiKey: (rawApiKey ?? '').trim(),
    projectId: (rawProjectId ?? '').trim(),
  );
}

String? _queryValue(String text, String key) {
  final match = RegExp(
    '${RegExp.escape(key)}=([^&]*)',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return null;
  final value = match.group(1)?.trim() ?? '';
  if (value.isEmpty) return null;
  return Uri.decodeQueryComponent(value.replaceAll('+', ' '));
}

enum InviteProjectApply { applied, alreadySame, missingKeys, conflict }

Future<InviteProjectApply> applyInviteProject(SpaceInvite invite) async {
  if (!invite.hasProject) {
    if (isRemoteSpaceCloudReady()) return InviteProjectApply.alreadySame;
    return InviteProjectApply.missingKeys;
  }
  final current = currentFirebaseProjectConfig();
  if (current != null &&
      current.isUsable &&
      current.projectId != invite.projectId) {
    return InviteProjectApply.conflict;
  }
  if (current != null &&
      current.isUsable &&
      current.projectId == invite.projectId) {
    return InviteProjectApply.alreadySame;
  }
  await applyFirebaseProjectConfig(invite.projectConfig);
  return InviteProjectApply.applied;
}

bool isCloudPermissionError(Object error) {
  final text = error.toString().toLowerCase();
  return text.contains('permission') ||
      text.contains('403') ||
      text.contains('insufficient');
}

String? _pathToken(Uri uri, String name) {
  final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  if (uri.scheme == spaceInviteScheme && uri.host == name) {
    if (segments.isNotEmpty) return segments.first;
    return uri.queryParameters['code'] ?? uri.queryParameters['token'];
  }
  if (segments.length >= 2 && segments.first == name) return segments[1];
  if (segments.length == 1 &&
      segments.first == name &&
      (uri.queryParameters['code'] ?? uri.queryParameters['token']) != null) {
    return uri.queryParameters['code'] ?? uri.queryParameters['token'];
  }
  return null;
}

/// `/book/:token` — код пространства, не мини-сервер.
SpaceInvite? parseBookSpaceInvite(Uri uri) {
  final code = _pathToken(uri, 'book');
  if (code == null || code.isEmpty) return null;
  return SpaceInvite(
    code: code,
    kind: profileKindFromName(
      uri.queryParameters['kind'],
      fallback: ProfileKind.booking,
    ),
    name: uri.queryParameters['name'],
    apiKey: uri.queryParameters['apiKey'] ?? uri.queryParameters['api_key'] ?? '',
    projectId:
        uri.queryParameters['projectId'] ??
        uri.queryParameters['project_id'] ??
        '',
  );
}

String? parseGroupPlanToken(Uri uri) => _pathToken(uri, 'plan');

String encodeGroupPlanLink(String token) => Uri(
  scheme: spaceInviteScheme,
  host: 'plan',
  path: token,
).toString();

String encodeBookSpaceLink(String code) => Uri(
  scheme: spaceInviteScheme,
  host: 'book',
  path: code,
).toString();
