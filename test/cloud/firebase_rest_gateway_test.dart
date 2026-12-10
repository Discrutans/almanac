import 'dart:async';

import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/firebase_rest_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('hung Firestore request hits the client timeout', () async {
    final gateway = FirebaseRestGateway(
      config: const FirebaseProjectConfig(apiKey: 'key', projectId: 'demo'),
      store: MemoryRestAuthStore(),
      timeout: const Duration(milliseconds: 40),
      httpClient: MockClient((_) => Completer<http.Response>().future),
    );
    await expectLater(
      gateway.signInAnonymously(),
      throwsA(isA<TimeoutException>()),
    );
  });
}
