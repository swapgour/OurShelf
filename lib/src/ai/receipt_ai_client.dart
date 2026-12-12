import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../data/image_compression.dart';
import '../notifications/push_trigger.dart' show kNotifyWorkerUrl;
import 'ai_access_exception.dart';

/// One item the AI extracted from a scanned receipt/order's raw OCR text.
class AiParsedItem {
  const AiParsedItem({required this.name, this.quantity, this.unit, this.price});

  final String name;
  final String? quantity;
  final String? unit;
  final double? price;
}

/// Sends raw OCR lines from a scanned receipt/bill/order PDF to the same
/// Cloudflare Worker used for Ask AI, which hands them to a free Groq model
/// to extract a clean item list — far more reliable than regex heuristics
/// on messy, out-of-order OCR text (receipts, and especially multi-column
/// app order-confirmation PDFs, vary wildly in layout).
class ReceiptAiClient {
  ReceiptAiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  bool get isConfigured => !kNotifyWorkerUrl.contains('REPLACE-ME');

  // The model is told "price: a plain number" and "quantity: a string", but
  // JSON-mode LLM output doesn't always honor that strictly (a price can
  // come back quoted as "170.00", or a quantity unquoted as 0.21) — a bare
  // `as num?`/`as String?` cast would throw on a mismatch and silently lose
  // every item on the whole scan to the local-parser fallback, rather than
  // just coercing the one value that's shaped slightly differently.
  static double? _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.replaceAll(',', '').trim());
    return null;
  }

  static String? _asString(dynamic v) {
    if (v is String) return v.trim();
    if (v is num) return v.toString();
    return null;
  }

  Future<List<AiParsedItem>> parseItems({
    required String groupId,
    required List<String> rawLines,
  }) {
    return _postAndDecode({
      'type': 'parse_items',
      'groupId': groupId,
      'rawLines': rawLines,
    });
  }

  // "AI scan" mode: send the photo itself to a vision-capable ChatGPT
  // model instead of relying on on-device OCR text — lets the model read
  // items/quantities/amounts straight off the image, which on-device OCR
  // can badly mangle on an angled or glare-heavy photo. Compressed first
  // (same helper already used for document uploads) so the base64 payload
  // stays reasonably small for both upload time and vision-token cost.
  Future<List<AiParsedItem>> parseItemsFromImage({
    required String groupId,
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
  }) async {
    final compressed = await compressImageIfNeeded(imageBytes, 2 * 1024 * 1024);
    return _postAndDecode({
      'type': 'parse_receipt_image',
      'groupId': groupId,
      'imageBase64': base64Encode(compressed),
      'mimeType': mimeType,
    });
  }

  Future<List<AiParsedItem>> _postAndDecode(Map<String, dynamic> body) async {
    if (!isConfigured) {
      throw StateError("Ask AI isn't set up yet — the backend URL is unconfigured.");
    }
    final res = await _client
        .post(
          Uri.parse(kNotifyWorkerUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        // A long receipt (20+ items), or a photo for AI scan, asks the model
        // to extract and return a much bigger structured JSON response than
        // a short chat answer does — 25s (fine for Ask AI) was cutting these
        // off mid-request on just the kind of bill this feature exists for.
        .timeout(const Duration(seconds: 55));
    if (res.statusCode == 402) {
      final errBody = jsonDecode(res.body) as Map<String, dynamic>;
      throw AiAccessException(errBody['error'] as String? ?? 'ai_access_required');
    }
    if (res.statusCode != 200) {
      throw Exception('AI parsing failed (${res.statusCode}): ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => AiParsedItem(
            name: _asString(m['name']) ?? '',
            quantity: _asString(m['quantity']),
            unit: _asString(m['unit']),
            price: _asDouble(m['price']),
          ),
        )
        .where((i) => i.name.isNotEmpty)
        .toList();
  }
}
