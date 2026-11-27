/// Thrown by [AskAiClient]/[ReceiptAiClient] when the Worker's
/// `resolveAiAccess` refuses the request — either nobody's paying for
/// tokens right now (`ai_access_required`: no subscription, no BYOK key,
/// free monthly quota used up) or a household's own saved key stopped
/// working (`byok_key_invalid`: revoked, rate-limited, etc). Callers use
/// [code] to decide what to show — the combined subscribe/BYOK screen for
/// the former, a "your saved key stopped working" hint for the latter.
class AiAccessException implements Exception {
  const AiAccessException(this.code);

  final String code;

  bool get requiresAccess => code == 'ai_access_required';
  bool get byokKeyInvalid => code == 'byok_key_invalid';

  @override
  String toString() => 'AiAccessException($code)';
}
