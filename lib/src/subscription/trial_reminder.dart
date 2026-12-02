import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app.dart';
import '../data/group.dart';
import '../features/subscription/ai_access_screen.dart';

/// Nudges a household that's in the last few days of its free trial —
/// once per calendar day at most, and never for a subscribed or
/// BYOK-configured household (those have nothing to be nudged about).
/// Shows both an immediate local notification and an in-app popup from
/// the same check, called once per app session from `AppShell`.
class TrialReminder {
  TrialReminder._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> _ensureInitialized() async {
    if (_initialized) return;
    const androidSettings = AndroidInitializationSettings('ic_launcher');
    await _plugin.initialize(settings: const InitializationSettings(android: androidSettings));
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _initialized = true;
  }

  static Future<void> maybeShow(BuildContext context, String groupId, Group? group) async {
    // Nothing to nudge about: no countdown at all (grandfathered or still
    // loading), already subscribed, has a BYOK key, or already expired
    // (TrialLockedScreen owns that case instead).
    final daysLeft = trialDaysRemaining(group);
    if (daysLeft == null || daysLeft > 3) return;
    if (isGroupSubscribed(group) || group?.aiConfig.provider != null) return;
    if (isTrialExpired(group)) return;

    final prefs = await SharedPreferences.getInstance();
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString('lastTrialNudgeShownDate') == todayKey) return;
    await prefs.setString('lastTrialNudgeShownDate', todayKey);

    final body = daysLeft == 0
        ? "Your free trial ends today — subscribe to keep your household's list, pantry and dashboard working."
        : '$daysLeft day${daysLeft == 1 ? '' : 's'} left in your free trial — subscribe to keep OurShelf working for your household.';

    try {
      await _ensureInitialized();
      await _plugin.show(
        id: 1001,
        title: 'OurShelf trial ending soon',
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'trial_reminders',
            'Trial reminders',
            channelDescription: "Lets you know when your household's free trial is about to end.",
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {
      // Notification permission denied, or unsupported — the in-app popup
      // below still gets the message across either way.
    }

    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (_) => _TrialNudgeDialog(daysLeft: daysLeft, body: body, groupId: groupId),
    );
  }
}

class _TrialNudgeDialog extends StatelessWidget {
  const _TrialNudgeDialog({required this.daysLeft, required this.body, required this.groupId});

  final int daysLeft;
  final String body;
  final String groupId;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(gradient: royalGradient, shape: BoxShape.circle),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 30),
            ),
            const SizedBox(height: 16),
            Text(
              daysLeft == 0
                  ? 'Your trial ends today'
                  : '$daysLeft day${daysLeft == 1 ? '' : 's'} left in your free trial',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: ourShelfTextSecondary, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => AiAccessScreen(groupId: groupId)),
                  );
                },
                child: const Text('Subscribe or add a free key'),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Maybe later'),
            ),
          ],
        ),
      ),
    );
  }
}
