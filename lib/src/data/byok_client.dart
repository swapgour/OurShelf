import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import '../ai/ai_access_exception.dart';
import '../notifications/push_trigger.dart' show kNotifyWorkerUrl;

/// Saving a "bring your own key" AI credential and clearing it work
/// differently on purpose: saving goes through the Worker so the key can
/// be validated with a live call *before* it's accepted (a direct
/// Firestore write could only save blind, leaving a typo'd or revoked key
/// undiscovered until the next Ask AI attempt); clearing needs no
/// validation, so it's just a couple of ordinary Firestore writes.
class ByokClient {
  ByokClient({http.Client? client, FirebaseFirestore? firestore})
    : _client = client ?? http.Client(),
      _firestore = firestore ?? FirebaseFirestore.instance;

  final http.Client _client;
  final FirebaseFirestore _firestore;

  /// Throws [AiAccessException] (with a specific, directly displayable
  /// [AiAccessException.message]) if the key doesn't actually work.
  Future<void> saveKey({
    required String groupId,
    required String provider,
    required String apiKey,
    required String uid,
    String? model,
  }) async {
    final res = await _client
        .post(
          Uri.parse(kNotifyWorkerUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'type': 'save_byok_key',
            'groupId': groupId,
            'provider': provider,
            'apiKey': apiKey,
            'uid': uid,
            'model': ?model,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      throw AiAccessException(body['error'] as String? ?? 'byok_key_invalid');
    }
  }

  Future<void> clearKey(String groupId) async {
    final groupRef = _firestore.collection('groups').doc(groupId);
    await groupRef.collection('secrets').doc('byok').delete();
    await groupRef.update({
      'aiConfig': {'provider': null, 'model': null, 'configuredByUid': null, 'configuredAt': null},
    });
  }
}
