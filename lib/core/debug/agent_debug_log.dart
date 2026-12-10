import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Debug-mode ingest for the GitHub Pages / web storage pass.
void agentDebugLog({
  required String hypothesisId,
  required String location,
  required String message,
  Map<String, Object?> data = const {},
}) {
  if (!kDebugMode) return;
  // #region agent log
  http
      .post(
        Uri.parse(
          'http://127.0.0.1:7469/ingest/e653cb1b-f247-4e8f-aeb6-1f1a24267c6b',
        ),
        headers: {
          'Content-Type': 'application/json',
          'X-Debug-Session-Id': 'cd7abf',
        },
        body: jsonEncode({
          'sessionId': 'cd7abf',
          'runId': 'web-storage',
          'hypothesisId': hypothesisId,
          'location': location,
          'message': message,
          'data': data,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        }),
      )
      .ignore();
  // #endregion
}
