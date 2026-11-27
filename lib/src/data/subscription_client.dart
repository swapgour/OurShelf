import 'dart:convert';

import 'package:http/http.dart' as http;

import '../notifications/push_trigger.dart' show kNotifyWorkerUrl;

/// Asks the Worker to verify a just-completed Play Billing purchase (via
/// the Play Developer API) and, if genuine, record it on the group — the
/// Worker is the only writer of `groups/{groupId}.subscription`, since a
/// direct client write could just fake an active subscription for free
/// (see firestore.rules).
class SubscriptionClient {
  SubscriptionClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<void> verifyPurchase({
    required String groupId,
    required String purchaseToken,
    required String productId,
    required String basePlanId,
  }) async {
    final res = await _client
        .post(
          Uri.parse(kNotifyWorkerUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'type': 'verify_purchase',
            'groupId': groupId,
            'purchaseToken': purchaseToken,
            'productId': productId,
            'basePlanId': basePlanId,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw Exception('Could not verify purchase (${res.statusCode}): ${res.body}');
    }
  }
}
