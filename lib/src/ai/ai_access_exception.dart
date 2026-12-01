/// Thrown by [AskAiClient]/[ReceiptAiClient] when the Worker's
/// `resolveAiAccess` refuses the request, or the household's own BYOK key
/// failed on the actual model call. [code] is one of:
/// - `ai_access_required`: no subscription, no BYOK key, free monthly
///   quota used up — show the combined subscribe/BYOK screen.
/// - `byok_key_invalid`: the saved key itself is wrong/revoked (the
///   provider returned 401/403) — the household needs to fix it.
/// - `byok_rate_limited`: the key works, but hit the provider's rate
///   limit (429) — transient, no action needed beyond waiting.
/// - `byok_temporary_error`: some other failure (5xx, network) on an
///   otherwise-valid key — also transient.
class AiAccessException implements Exception {
  const AiAccessException(this.code);

  final String code;

  bool get requiresAccess => code == 'ai_access_required';
  bool get byokKeyInvalid => code == 'byok_key_invalid';
  bool get byokRateLimited => code == 'byok_rate_limited';
  bool get byokTemporaryError => code == 'byok_temporary_error';
  bool get isByokFailure => byokKeyInvalid || byokRateLimited || byokTemporaryError;

  /// A short, specific explanation for whichever [code] this is — safe to
  /// show directly in the UI.
  String get message => switch (code) {
    'byok_key_invalid' =>
      'Your saved AI key was rejected — it may be wrong or revoked. Check it in Subscription & AI settings.',
    'byok_rate_limited' =>
      "Your AI key just hit its provider's rate limit — try again in a minute.",
    'byok_temporary_error' =>
      "Couldn't reach your AI provider right now — this usually clears up on its own, try again shortly.",
    _ => "AI isn't unlocked for this household yet.",
  };

  @override
  String toString() => 'AiAccessException($code)';
}
