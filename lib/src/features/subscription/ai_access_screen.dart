import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ai/ai_access_exception.dart';
import '../../app.dart';
import '../../auth/auth_providers.dart';
import '../../data/byok_client.dart';
import '../../data/group.dart';
import '../../data/providers.dart';
import '../../subscription/play_billing_service.dart';

const _openAiModels = ['gpt-4o-mini', 'gpt-4o', 'gpt-4.1-mini'];

/// "How do I get AI" in one place — subscribe (simplest, zero setup, paid
/// for the whole household from one payment), or bring your own free
/// Groq/OpenAI key (free forever, a few minutes of one-time setup). Pushed
/// whenever Ask AI/receipt-parsing reports `ai_access_required`, and
/// reachable directly from More → Settings.
class AiAccessScreen extends ConsumerStatefulWidget {
  const AiAccessScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<AiAccessScreen> createState() => _AiAccessScreenState();
}

class _AiAccessScreenState extends ConsumerState<AiAccessScreen> {
  final _billing = PlayBillingService();
  final _byok = ByokClient();
  final _keyController = TextEditingController();

  List<SubscriptionPlan>? _plans;
  String? _plansError;
  bool _buying = false;
  bool _savingKey = false;

  String _provider = 'groq';
  String _openAiModel = _openAiModels.first;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    try {
      final plans = await _billing.loadPlans();
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _plansError = plans.isEmpty ? 'Subscriptions aren\'t set up yet — try again later.' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _plansError = 'Subscriptions aren\'t available right now.');
    }
  }

  void _buy(SubscriptionPlan plan) {
    setState(() => _buying = true);
    _billing.buy(
      plan,
      groupId: widget.groupId,
      onResult: (success, error) {
        if (!mounted) return;
        setState(() => _buying = false);
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Subscribed! AI is unlocked for your whole household.')),
          );
          Navigator.of(context).pop();
        } else if (error != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not complete purchase: $error')),
          );
        }
      },
    );
  }

  Future<void> _saveKey() async {
    final apiKey = _keyController.text.trim();
    if (apiKey.isEmpty) return;
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    setState(() => _savingKey = true);
    try {
      await _byok.saveKey(
        groupId: widget.groupId,
        provider: _provider,
        apiKey: apiKey,
        uid: uid,
        model: _provider == 'openai' ? _openAiModel : null,
      );
      if (!mounted) return;
      _keyController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Key saved — Ask AI is unlocked for your whole household.')),
      );
    } on AiAccessException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('That key didn\'t work: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  Future<void> _removeKey() async {
    await _byok.clearKey(widget.groupId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Key removed')));
  }

  @override
  void dispose() {
    _billing.dispose();
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = ref.watch(groupStreamProvider(widget.groupId)).value;
    final subscribed = isGroupSubscribed(group);
    final aiConfig = group?.aiConfig ?? const AiConfig(provider: null, model: null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Unlock AI'),
        flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: royalHeaderGradient)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (subscribed)
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: ourShelfSuccess.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: ourShelfSuccess),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Your household is subscribed — AI is fully unlocked.'),
                  ),
                ],
              ),
            ),
          const Text('Subscribe', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 4),
          Text(
            'Simplest option — no setup. One payment unlocks AI for everyone in your household.',
            style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (_plansError != null)
            Text(_plansError!, style: TextStyle(color: ourShelfTextSecondary))
          else if (_plans == null)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else
            Row(
              children: [
                for (final plan in _plans!)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _PlanCard(
                        plan: plan,
                        busy: _buying,
                        onTap: () => _buy(plan),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'Or use your own free key',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          const SizedBox(height: 4),
          Text(
            'Create a free account with Groq or OpenAI yourself, paste the key '
            'here once, and Ask AI runs on your own account — free, no subscription '
            'needed. One person in your household does this; everyone benefits.',
            style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          if (aiConfig.provider != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: ourShelfCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ourShelfBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Currently using your own ${aiConfig.provider == 'groq' ? 'Groq' : 'OpenAI'} key'
                      '${aiConfig.model != null ? ' (${aiConfig.model})' : ''}.',
                    ),
                  ),
                  TextButton(onPressed: _removeKey, child: const Text('Remove')),
                ],
              ),
            ),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Groq (recommended, free)'),
                selected: _provider == 'groq',
                onSelected: (_) => setState(() => _provider = 'groq'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('OpenAI'),
                selected: _provider == 'openai',
                onSelected: (_) => setState(() => _provider = 'openai'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _keyController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'API key',
              hintText: 'Paste your key here',
              border: OutlineInputBorder(),
            ),
          ),
          if (_provider == 'openai') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _openAiModel,
              decoration: const InputDecoration(labelText: 'Model', border: OutlineInputBorder()),
              items: [
                for (final m in _openAiModels) DropdownMenuItem(value: m, child: Text(m)),
              ],
              onChanged: (v) => setState(() => _openAiModel = v ?? _openAiModel),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'Model: auto-picked for you (whichever current Groq model answers '
              'best) — nothing to choose.',
              style: TextStyle(color: ourShelfTextSecondary, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _savingKey ? null : _saveKey,
              child: _savingKey
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save key'),
            ),
          ),
          const SizedBox(height: 20),
          _HowToGetAKey(provider: _provider),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.busy, required this.onTap});

  final SubscriptionPlan plan;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isYearly = plan.basePlanId == 'yearly';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ourShelfCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ourShelfBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isYearly ? 'Yearly' : 'Monthly', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(plan.formattedPrice, style: TextStyle(color: ourShelfSeed, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: busy ? null : onTap,
              child: const Text('Subscribe'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToGetAKey extends StatelessWidget {
  const _HowToGetAKey({required this.provider});

  final String provider;

  @override
  Widget build(BuildContext context) {
    final isGroq = provider == 'groq';
    final url = isGroq ? 'https://console.groq.com/keys' : 'https://platform.openai.com/api-keys';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ourShelfSeed.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How to get a free ${isGroq ? 'Groq' : 'OpenAI'} key',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Text(
            isGroq
                ? '1. Open the link below and sign up (free, no card needed)\n'
                    '2. Tap "Create API Key"\n'
                    '3. Copy the key and paste it above'
                : '1. Open the link below and sign in or sign up\n'
                    '2. Tap "Create new secret key"\n'
                    '3. Copy the key and paste it above (OpenAI keys aren\'t free — '
                    'check their pricing first)',
            style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5, height: 1.5),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(url.replaceFirst('https://', '')),
          ),
        ],
      ),
    );
  }
}
