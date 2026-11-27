import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/group.dart';
import '../data/providers.dart';
import '../features/subscription/ai_access_screen.dart';

/// Gates a subscription-only feature (currently just Pantry PDF export —
/// BYOK deliberately doesn't apply here, since PDF export costs nothing to
/// run; gating it was a monetization choice, not a cost one, so a free AI
/// key shouldn't also unlock it). Pushes [AiAccessScreen] and returns
/// `false` if the household isn't subscribed; returns `true` immediately
/// otherwise.
Future<bool> ensureSubscribed(BuildContext context, WidgetRef ref, String groupId) async {
  final group = ref.read(groupStreamProvider(groupId)).value;
  if (isGroupSubscribed(group)) return true;
  if (!context.mounted) return false;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => AiAccessScreen(groupId: groupId)),
  );
  final refreshed = ref.read(groupStreamProvider(groupId)).value;
  return isGroupSubscribed(refreshed);
}
