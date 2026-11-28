import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('storage writes are owner-only and delete skips size', () {
    final rules = File('firebase/storage.rules').readAsStringSync();
    expect(rules, contains("data.role == 'owner'"));
    expect(rules, contains('allow create, update: if isSpaceOwner()'));
    expect(rules, contains('request.resource.size < 6 * 1024 * 1024'));
    expect(rules, contains('allow delete: if isSpaceOwner();'));
    expect(rules, contains('allow read: if isSpaceMember();'));
    expect(rules, isNot(contains('allow write: if request.auth != null')));
  });
}
