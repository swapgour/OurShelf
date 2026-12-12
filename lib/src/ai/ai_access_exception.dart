/// Thrown by [AskAiClient]/[ReceiptAiClient] when the Worker's
/// `resolveAiAccess`/`resolveVisionAiAccess` refuses the request, or the
/// household's own BYOK key failed on the actual model call. [code] is one
/// of:
/// - `ai_access_required`: no subscription, no BYOK key, free monthly
///   quota used up — show the combined subscribe/BYOK screen.
/// - `vision_access_required`: image-based "AI scan" specifically needs a
///   subscription or an OpenAI BYOK key — a Groq-only BYOK key or the free
///   quota (both Groq) don't apply here, unlike the text-based paths.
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
  bool get requiresVisionAccess => code == 'vision_access_required';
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
    'vision_access_required' =>
      "AI scan needs a subscription or your own OpenAI key — a Groq key or the free tier don't cover reading photos directly yet.",
    _ => "AI isn't unlocked for this household yet.",
  };

  @override
  String toString() => 'AiAccessException($code)';
}
