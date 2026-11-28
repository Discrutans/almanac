import 'dart:convert';

import 'package:almanac/cloud/firestore_rest_codec.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// In-memory Auth + Firestore REST for [RestSpaceCloud] tests.
class FakeFirebaseRest {
  FakeFirebaseRest({this.projectId = 'demo-project', this.apiKey = 'test-key'});

  final String projectId;
  final String apiKey;
  final docs = <String, Map<String, dynamic>>{};
  var uidCounter = 0;
  var failNextCommitWithQuota = false;

  String get documentsRoot =>
      'projects/$projectId/databases/(default)/documents';

  http.Client get client => MockClient(handle);

  Future<http.Response> handle(http.Request request) async {
    final url = request.url.toString();
    if (url.contains('accounts:signUp')) {
      return _json({
        'idToken': 'id-anon',
        'refreshToken': 'refresh-anon',
        'localId': 'anon-${++uidCounter}',
        'expiresIn': '3600',
      });
    }
    if (url.contains('accounts:signInWithIdp')) {
      return _json({
        'idToken': 'id-google',
        'refreshToken': 'refresh-google',
        'localId': 'google-${++uidCounter}',
        'expiresIn': '3600',
        'providerUserInfo': [
          {'providerId': 'google.com'},
        ],
      });
    }
    if (url.contains('securetoken.googleapis.com')) {
      return _json({
        'id_token': 'id-refreshed',
        'refresh_token': 'refresh-google',
        'user_id': 'google-1',
        'expires_in': '3600',
      });
    }
    if (!url.contains('firestore.googleapis.com')) {
      return http.Response('not found', 404);
    }
    final suffix = url.split('/documents').last;
    if (request.method == 'POST' && suffix.startsWith(':commit')) {
      return _commit(request.body);
    }
    if (request.method == 'POST' && suffix.startsWith(':runQuery')) {
      return _runQuery(request.body);
    }
    final path = _pathFromUrl(url);
    if (request.method == 'GET') {
      if (_isCollection(path)) return _list(path);
      final data = docs[path];
      if (data == null) return http.Response('{"error":{"code":404}}', 404);
      return _json(_documentJson(path, data));
    }
    if (request.method == 'PATCH') {
      final decoded = jsonDecode(request.body);
      final incoming = decoded is Map ? decoded['fields'] : null;
      final current = Map<String, dynamic>.from(docs[path] ?? const {});
      current.addAll(decodeFirestoreFields(incoming));
      docs[path] = current;
      return _json(_documentJson(path, current));
    }
    if (request.method == 'DELETE') {
      docs.remove(path);
      return http.Response('{}', 200);
    }
    return http.Response('{"error":{"message":"unhandled"}}', 400);
  }

  http.Response _commit(String body) {
    if (failNextCommitWithQuota) {
      failNextCommitWithQuota = false;
      return http.Response(
        jsonEncode({
          'error': {
            'code': 429,
            'status': 'RESOURCE_EXHAUSTED',
            'message': 'Quota exceeded',
          },
        }),
        429,
      );
    }
    final decoded = jsonDecode(body);
    final writes = decoded is Map ? decoded['writes'] : null;
    if (writes is! List) {
      return http.Response('{"error":{"message":"no writes"}}', 400);
    }
    for (final write in writes) {
      if (write is! Map) continue;
      if (write['delete'] is String) {
        docs.remove(_pathFromName(write['delete'] as String));
        continue;
      }
      final update = write['update'];
      if (update is! Map) continue;
      final path = _pathFromName(update['name'] as String? ?? '');
      final exists = write['currentDocument'] is Map
          ? (write['currentDocument'] as Map)['exists'] == true
          : null;
      final has = docs.containsKey(path);
      if (exists == false && has) {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 400,
              'status': 'FAILED_PRECONDITION',
              'message': 'already exists',
            },
          }),
          400,
        );
      }
      docs[path] = decodeFirestoreFields(update['fields']);
    }
    return _json({'writeResults': []});
  }

  http.Response _runQuery(String body) {
    final decoded = jsonDecode(body);
    final map = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : const <String, dynamic>{};
    final parentName = map['parent'] as String? ?? '';
    final parentPath = parentName.endsWith('/documents')
        ? ''
        : _pathFromName(parentName);
    final query = map['structuredQuery'];
    final queryMap = query is Map
        ? Map<String, dynamic>.from(query)
        : const <String, dynamic>{};
    final from = queryMap['from'];
    final fromFirst = from is List && from.isNotEmpty ? from.first : null;
    final collectionId = fromFirst is Map
        ? fromFirst['collectionId'] as String? ?? ''
        : '';
    final allDescendants = fromFirst is Map && fromFirst['allDescendants'] == true;
    final matched = <Map<String, dynamic>>[];
    docs.forEach((path, fields) {
      if (!_inQuery(path, parentPath, collectionId, allDescendants)) return;
      if (!_matchesWhere(fields, queryMap['where'])) return;
      matched.add(_documentJson(path, fields));
    });
    return http.Response(
      jsonEncode([
        for (final doc in matched) {'document': doc},
      ]),
      200,
      headers: {'content-type': 'application/json'},
    );
  }

  http.Response _list(String collectionPath) {
    final prefix = '$collectionPath/';
    final documents = [
      for (final entry in docs.entries)
        if (entry.key.startsWith(prefix) &&
            !entry.key.substring(prefix.length).contains('/'))
          _documentJson(entry.key, entry.value),
    ];
    return _json({'documents': documents});
  }

  bool _inQuery(
    String path,
    String parentPath,
    String collectionId,
    bool allDescendants,
  ) {
    final parts = path.split('/');
    if (parts.isEmpty || parts.last.isEmpty) return false;
    if (parts.length < 2) return false;
    if (parts[parts.length - 2] != collectionId) return false;
    if (allDescendants) return true;
    if (parentPath.isEmpty) {
      return parts.length == 2;
    }
    final expectedPrefix = '$parentPath/$collectionId/';
    return path.startsWith(expectedPrefix) &&
        !path.substring(expectedPrefix.length).contains('/');
  }

  bool _matchesWhere(Map<String, dynamic> fields, Object? where) {
    if (where is! Map) return true;
    final composite = where['compositeFilter'];
    if (composite is Map) {
      final filters = composite['filters'];
      if (filters is! List) return true;
      for (final filter in filters) {
        if (filter is Map && !_matchesFieldFilter(fields, filter['fieldFilter'])) {
          return false;
        }
      }
      return true;
    }
    return _matchesFieldFilter(fields, where['fieldFilter']);
  }

  bool _matchesFieldFilter(Map<String, dynamic> fields, Object? filter) {
    if (filter is! Map) return true;
    final field = filter['field'];
    final name = field is Map ? field['fieldPath'] as String? ?? '' : '';
    final op = filter['op'] as String? ?? '';
    final raw = decodeFirestoreValue(filter['value']);
    final actual = fields[name];
    final left = _asDateOrValue(actual);
    final right = _asDateOrValue(raw);
    if (left is DateTime && right is DateTime) {
      return switch (op) {
        'GREATER_THAN_OR_EQUAL' => !left.isBefore(right),
        'LESS_THAN' => left.isBefore(right),
        'EQUAL' => left.isAtSameMomentAs(right),
        _ => true,
      };
    }
    return true;
  }

  Object? _asDateOrValue(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? value;
    return value;
  }

  Map<String, dynamic> _documentJson(
    String path,
    Map<String, dynamic> fields,
  ) {
    return {
      'name': '$documentsRoot/$path',
      'fields': encodeFirestoreFields(fields),
    };
  }

  String _pathFromUrl(String url) {
    final withoutQuery = url.split('?').first;
    const marker = '/documents/';
    final index = withoutQuery.indexOf(marker);
    if (index < 0) return '';
    return Uri.decodeComponent(withoutQuery.substring(index + marker.length));
  }

  String _pathFromName(String name) {
    const marker = '/documents/';
    final index = name.indexOf(marker);
    if (index < 0) return name;
    return name.substring(index + marker.length);
  }

  bool _isCollection(String path) {
    if (path.isEmpty) return true;
    return path.split('/').length.isOdd;
  }

  http.Response _json(Object body) {
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}
