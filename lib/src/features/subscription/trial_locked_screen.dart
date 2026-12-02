import 'package:flutter/material.dart';

import '../../app.dart';
import 'ai_access_screen.dart';

/// Replaces the *entire* app shell (every tab, not just AI/PDF export)
/// once a household's 14-day free trial has run out with neither a
/// subscription nor a BYOK key — see `AppShell`, the only place this is
/// shown from. Nothing here needs manual dismissing: the moment the
/// household subscribes or saves a BYOK key, the group doc AppShell
/// already watches updates and this screen is simply replaced.
class TrialLockedScreen extends StatelessWidget {
  const TrialLockedScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: royalGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.lock_outline, size: 48, color: Colors.white),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Your free trial has ended',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "OurShelf's 14-day trial for your household is over. "
                    'Subscribe to keep using your shared list, pantry and '
                    'dashboard — or add your own free Groq/OpenAI key to '
                    'keep going without paying anything.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14.5, height: 1.5),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ourShelfAccent,
                        foregroundColor: const Color(0xFF2B0A4E),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => AiAccessScreen(groupId: groupId)),
                      ),
                      child: const Text(
                        'Subscribe or add a free key',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
