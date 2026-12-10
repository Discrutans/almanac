import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'firebase_project_config.dart';
import 'firestore_rest_codec.dart';
import 'space_quota.dart';

class FirebaseRestException implements Exception {
  FirebaseRestException({
    required this.statusCode,
    required this.message,
    this.status = '',
  });

  final int statusCode;
  final String message;
  final String status;

  bool get isQuota =>
      statusCode == 429 ||
      status.toUpperCase() == 'RESOURCE_EXHAUSTED' ||
      isSpaceQuotaError(message);

  bool get isPrecondition =>
      statusCode == 400 &&
      (status.toUpperCase() == 'FAILED_PRECONDITION' ||
          message.toLowerCase().contains('precondition') ||
          message.toLowerCase().contains('already exists') ||
          message.toLowerCase().contains('exists'));

  bool get isPermission =>
      statusCode == 403 ||
      status.toUpperCase() == 'PERMISSION_DENIED' ||
      message.toLowerCase().contains('permission');

  @override
  String toString() => message;
}

class RestAuthSession {
  const RestAuthSession({
    required this.idToken,
    required this.refreshToken,
    required this.uid,
    required this.isGoogle,
    required this.expiresAt,
  });

  final String idToken;
  final String refreshToken;
  final String uid;
  final bool isGoogle;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().toUtc().isAfter(
    expiresAt.subtract(const Duration(minutes: 2)),
  );

  Map<String, dynamic> toJson() => {
    'idToken': idToken,
    'refreshToken': refreshToken,
    'uid': uid,
    'isGoogle': isGoogle,
    'expiresAt': expiresAt.toIso8601String(),
  };

  factory RestAuthSession.fromJson(Map<String, dynamic> json) {
    return RestAuthSession(
      idToken: json['idToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      isGoogle: json['isGoogle'] == true,
      expiresAt:
          DateTime.tryParse(json['expiresAt'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

abstract interface class RestAuthStore {
  Future<RestAuthSession?> read();

  Future<void> write(RestAuthSession session);

  Future<void> clear();
}

class MemoryRestAuthStore implements RestAuthStore {
  RestAuthSession? session;

  @override
  Future<RestAuthSession?> read() async => session;

  @override
  Future<void> write(RestAuthSession value) async {
    session = value;
  }

  @override
  Future<void> clear() async {
    session = null;
  }
}

class SecureRestAuthStore implements RestAuthStore {
  SecureRestAuthStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'almanac.firebase.rest.session';
  final FlutterSecureStorage _storage;

  @override
  Future<RestAuthSession?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return RestAuthSession.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(RestAuthSession session) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(session.toJson()));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }
}

class RestWrite {
  RestWrite.update(this.path, this.fields, {this.exists, this.updateMask})
    : delete = false;

  RestWrite.deleteDoc(this.path)
    : fields = const {},
      exists = null,
      updateMask = null,
      delete = true;

  final String path;
  final Map<String, dynamic> fields;
  final bool? exists;
  final List<String>? updateMask;
  final bool delete;
}

class _DeadlineClient extends http.BaseClient {
  _DeadlineClient(this._inner, this.timeout);

  final http.Client _inner;
  final Duration timeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _inner.send(request).timeout(timeout);
  }

  @override
  void close() => _inner.close();
}

class RestDocument {
  const RestDocument({required this.id, required this.fields});

  final String id;
  final Map<String, dynamic> fields;
}

class FirebaseRestGateway {
  FirebaseRestGateway({
    required this.config,
    required this.store,
    http.Client? httpClient,
    this.now,
    Duration timeout = const Duration(seconds: 20),
  }) : _http = _DeadlineClient(httpClient ?? http.Client(), timeout);

  final FirebaseProjectConfig config;
  final RestAuthStore store;
  final http.Client _http;
  final DateTime Function()? now;
  RestAuthSession? _session;

  RestAuthSession? get session => _session;

  String? get uid => _session?.uid;

  bool get isGoogle => _session?.isGoogle == true;

  String get _documentsRoot =>
      'https://firestore.googleapis.com/v1/projects/${config.projectId}/databases/(default)/documents';

  String documentName(String path) => '$_documentsRoot/$path';

  Future<void> restore() async {
    _session ??= await store.read();
    if (_session != null &&
        _session!.isExpired &&
        _session!.refreshToken.isNotEmpty) {
      await _refresh();
    }
  }

  Future<void> signInAnonymously() async {
    await restore();
    if (_session != null) return;
    final body = await _postJson(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${config.apiKey}',
      ),
      const {'returnSecureToken': true},
      authorized: false,
    );
    await _applyAuthResponse(body, isGoogle: false);
  }

  Future<void> signInWithGoogleIdToken(String idToken) async {
    final body = await _postJson(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=${config.apiKey}',
      ),
      {
        'postBody': 'id_token=$idToken&providerId=google.com',
        'requestUri': 'http://localhost',
        'returnIdpCredential': true,
        'returnSecureToken': true,
      },
      authorized: false,
    );
    await _applyAuthResponse(body, isGoogle: true);
  }

  Future<void> signOut() async {
    _session = null;
    await store.clear();
  }

  Future<void> deleteAccount() async {
    await restore();
    final token = _session?.idToken;
    if (token == null || token.isEmpty) return;
    await _postJson(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:delete?key=${config.apiKey}',
      ),
      {'idToken': token},
      authorized: false,
    );
    await signOut();
  }

  Future<RestDocument?> getDocument(String path) async {
    final response = await _send(
      http.Request('GET', Uri.parse(documentName(path))),
    );
    if (response.statusCode == 404) return null;
    _throwIfFailed(response);
    return _parseDocument(jsonDecode(response.body));
  }

  Future<List<RestDocument>> listDocuments(String path) async {
    final response = await _send(
      http.Request('GET', Uri.parse(documentName(path))),
    );
    if (response.statusCode == 404) return const [];
    _throwIfFailed(response);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return const [];
    final documents = decoded['documents'];
    if (documents is! List) return const [];
    return [for (final item in documents) ?_parseDocument(item)];
  }

  Future<List<RestDocument>> runQuery({
    required String parent,
    required Map<String, dynamic> structuredQuery,
  }) async {
    final response = await _send(
      http.Request('POST', Uri.parse('$_documentsRoot:runQuery'))
        ..body = jsonEncode({
          'parent': parent.startsWith('projects/')
              ? parent
              : parent.isEmpty
              ? 'projects/${config.projectId}/databases/(default)/documents'
              : documentName(parent),
          'structuredQuery': structuredQuery,
        }),
    );
    _throwIfFailed(response);
    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item is Map && item['document'] != null)
          ?_parseDocument(item['document']),
    ];
  }

  Future<void> commit(List<RestWrite> writes) async {
    final payload = {
      'writes': [for (final write in writes) _encodeWrite(write)],
    };
    final response = await _send(
      http.Request('POST', Uri.parse('$_documentsRoot:commit'))
        ..body = jsonEncode(payload),
    );
    _throwIfFailed(response);
  }

  Future<void> patch(
    String path,
    Map<String, dynamic> fields, {
    List<String>? updateMask,
  }) async {
    final maskQuery = (updateMask ?? const <String>[])
        .map(Uri.encodeQueryComponent)
        .map((name) => 'updateMask.fieldPaths=$name')
        .join('&');
    final target = maskQuery.isEmpty
        ? Uri.parse(documentName(path))
        : Uri.parse('${documentName(path)}?$maskQuery');
    final response = await _send(
      http.Request('PATCH', target)
        ..body = jsonEncode({'fields': encodeFirestoreFields(fields)}),
    );
    _throwIfFailed(response);
  }

  Future<void> delete(String path) async {
    final response = await _send(
      http.Request('DELETE', Uri.parse(documentName(path))),
    );
    if (response.statusCode == 404) return;
    _throwIfFailed(response);
  }

  Map<String, dynamic> _encodeWrite(RestWrite write) {
    if (write.delete) {
      return {'delete': documentName(write.path)};
    }
    return {
      'update': {
        'name': documentName(write.path),
        'fields': encodeFirestoreFields(write.fields),
      },
      if (write.exists != null) 'currentDocument': {'exists': write.exists},
      if (write.updateMask != null)
        'updateMask': {'fieldPaths': write.updateMask},
    };
  }

  RestDocument? _parseDocument(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final name = map['name'] as String? ?? '';
    if (name.isEmpty) return null;
    return RestDocument(
      id: documentIdFromName(name),
      fields: decodeFirestoreFields(map['fields']),
    );
  }

  Future<void> _applyAuthResponse(
    Map<String, dynamic> body, {
    required bool isGoogle,
  }) async {
    final expiresIn = int.tryParse('${body['expiresIn'] ?? '3600'}') ?? 3600;
    final clock = now?.call() ?? DateTime.now().toUtc();
    final session = RestAuthSession(
      idToken: body['idToken'] as String? ?? '',
      refreshToken: body['refreshToken'] as String? ?? '',
      uid: body['localId'] as String? ?? '',
      isGoogle: isGoogle || _hasGoogleProvider(body),
      expiresAt: clock.add(Duration(seconds: expiresIn)),
    );
    if (session.idToken.isEmpty || session.uid.isEmpty) {
      throw FirebaseRestException(
        statusCode: 401,
        message: 'auth failed',
        status: 'UNAUTHENTICATED',
      );
    }
    _session = session;
    await store.write(session);
  }

  bool _hasGoogleProvider(Map<String, dynamic> body) {
    final info = body['providerUserInfo'];
    if (info is! List) return false;
    return info.any((item) {
      if (item is! Map) return false;
      return item['providerId'] == 'google.com';
    });
  }

  Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, dynamic> body, {
    required bool authorized,
  }) async {
    final request = http.Request('POST', uri)..body = jsonEncode(body);
    final response = await _send(request, authorized: authorized);
    _throwIfFailed(response);
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return const {};
  }

  Future<http.Response> _send(
    http.Request request, {
    bool authorized = true,
    bool retried = false,
  }) async {
    if (authorized) {
      await restore();
      if (_session != null && _session!.isExpired) {
        await _refresh();
      }
      final token = _session?.idToken;
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
    }
    request.headers.putIfAbsent('Content-Type', () => 'application/json');
    final streamed = await _http.send(request);
    final response = await http.Response.fromStream(streamed);
    if (authorized &&
        !retried &&
        response.statusCode == 401 &&
        _session?.refreshToken.isNotEmpty == true) {
      await _refresh();
      final retry = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..body = request.body;
      retry.headers['Authorization'] = 'Bearer ${_session!.idToken}';
      return _send(retry, authorized: authorized, retried: true);
    }
    return response;
  }

  Future<void> _refresh() async {
    final refresh = _session?.refreshToken;
    if (refresh == null || refresh.isEmpty) return;
    final response = await _http.post(
      Uri.parse(
        'https://securetoken.googleapis.com/v1/token?key=${config.apiKey}',
      ),
      headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
      body:
          'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(refresh)}',
    );
    if (response.statusCode >= 400) {
      _session = null;
      await store.clear();
      _throwIfFailed(response);
    }
    final decoded = jsonDecode(response.body);
    final map = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : const <String, dynamic>{};
    await _applyAuthResponse({
      'idToken': map['id_token'] ?? map['idToken'],
      'refreshToken': map['refresh_token'] ?? map['refreshToken'] ?? refresh,
      'localId': map['user_id'] ?? map['localId'] ?? _session?.uid,
      'expiresIn': map['expires_in'] ?? map['expiresIn'] ?? '3600',
    }, isGoogle: _session?.isGoogle == true);
  }

  void _throwIfFailed(http.Response response) {
    if (response.statusCode < 400) return;
    final parsed = _errorFromBody(response.body);
    throw FirebaseRestException(
      statusCode: response.statusCode,
      message: parsed.$1,
      status: parsed.$2,
    );
  }

  (String, String) _errorFromBody(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map) {
          return ('${error['message'] ?? body}', '${error['status'] ?? ''}');
        }
      }
    } catch (_) {}
    return (body, '');
  }
}
