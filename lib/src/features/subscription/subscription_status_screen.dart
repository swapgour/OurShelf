import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app.dart';
import '../../data/group.dart';
import '../../data/providers.dart';
import 'ai_access_screen.dart';

/// Shows the household's current AI access at a glance — subscribed, using
/// a BYOK key, or neither — and routes into [AiAccessScreen] either way
/// (to manage the subscription/key, or to set one up for the first time).
class SubscriptionStatusScreen extends ConsumerWidget {
  const SubscriptionStatusScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupStreamProvider(groupId)).value;
    final subscribed = isGroupSubscribed(group);
    final aiConfig = group?.aiConfig ?? const AiConfig(provider: null, model: null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscription & AI'),
        flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: royalHeaderGradient)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ourShelfCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ourShelfBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      subscribed
                          ? Icons.workspace_premium
                          : aiConfig.provider != null
                              ? Icons.vpn_key_outlined
                              : Icons.lock_outline,
                      color: subscribed ? ourShelfAccent : ourShelfTextSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        subscribed
                            ? 'Subscribed'
                            : aiConfig.provider != null
                                ? 'Using your own ${aiConfig.provider == 'groq' ? 'Groq' : 'OpenAI'} key'
                                : 'Not set up yet',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  subscribed
                      ? '${group!.subscription!.plan == 'yearly' ? 'Yearly' : 'Monthly'} plan'
                          '${group.subscription!.expiresAt != null ? ' · renews by ${DateFormat('d MMM yyyy').format(group.subscription!.expiresAt!)}' : ''}'
                      : aiConfig.provider != null
                          ? 'Ask AI and receipt scanning run on your own account, free.'
                          : "Ask AI and Pantry PDF export aren't unlocked yet.",
                  style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => AiAccessScreen(groupId: groupId)),
            ),
            child: Text(subscribed || aiConfig.provider != null ? 'Manage' : 'Unlock AI'),
          ),
        ],
      ),
    );
  }
}
