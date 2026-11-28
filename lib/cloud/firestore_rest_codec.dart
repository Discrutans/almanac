/// Dart maps ↔ Firestore REST `fields` / `value` JSON.
Map<String, dynamic> encodeFirestoreFields(Map<String, dynamic> data) {
  return {for (final entry in data.entries) entry.key: encodeFirestoreValue(entry.value)};
}

Map<String, dynamic> encodeFirestoreValue(Object? value) {
  if (value == null) return const {'nullValue': null};
  if (value is bool) return {'booleanValue': value};
  if (value is int) return {'integerValue': '$value'};
  if (value is double) return {'doubleValue': value};
  if (value is String) return {'stringValue': value};
  if (value is DateTime) {
    return {'timestampValue': _timestampString(value)};
  }
  if (value is Map) {
    return {
      'mapValue': {
        'fields': encodeFirestoreFields(Map<String, dynamic>.from(value)),
      },
    };
  }
  if (value is Iterable) {
    return {
      'arrayValue': {
        'values': [for (final item in value) encodeFirestoreValue(item)],
      },
    };
  }
  return {'stringValue': '$value'};
}

Map<String, dynamic> decodeFirestoreFields(Object? fields) {
  if (fields is! Map) return const {};
  return {
    for (final entry in fields.entries)
      entry.key.toString(): decodeFirestoreValue(entry.value),
  };
}

Object? decodeFirestoreValue(Object? value) {
  if (value is! Map) return value;
  final map = Map<String, dynamic>.from(value);
  if (map.containsKey('nullValue')) return null;
  if (map.containsKey('booleanValue')) return map['booleanValue'] == true;
  if (map.containsKey('integerValue')) {
    return int.tryParse('${map['integerValue']}') ?? 0;
  }
  if (map.containsKey('doubleValue')) {
    final raw = map['doubleValue'];
    if (raw is num) return raw.toDouble();
    return double.tryParse('$raw') ?? 0;
  }
  if (map.containsKey('stringValue')) return map['stringValue'] as String? ?? '';
  if (map.containsKey('timestampValue')) {
    return parseFirestoreTimestamp(map['timestampValue']);
  }
  if (map.containsKey('mapValue')) {
    final inner = map['mapValue'];
    final fields = inner is Map ? inner['fields'] : null;
    return decodeFirestoreFields(fields);
  }
  if (map.containsKey('arrayValue')) {
    final inner = map['arrayValue'];
    final values = inner is Map ? inner['values'] : null;
    if (values is! List) return const <Object?>[];
    return [for (final item in values) decodeFirestoreValue(item)];
  }
  if (map.containsKey('referenceValue')) {
    return map['referenceValue'] as String? ?? '';
  }
  return map;
}

DateTime? parseFirestoreTimestamp(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is Map) {
    return parseFirestoreTimestamp(value['timestampValue']);
  }
  return null;
}

String documentIdFromName(String name) {
  final parts = name.split('/');
  return parts.isEmpty ? name : parts.last;
}

String _timestampString(DateTime value) {
  final utc = value.toUtc();
  final iso = utc.toIso8601String();
  if (iso.endsWith('Z')) return iso;
  return '${iso}Z';
}
