import 'package:cloud_firestore/cloud_firestore.dart';

class GroupMember {
  const GroupMember({
    required this.uid,
    required this.displayName,
    required this.role,
  });

  final String uid;
  final String displayName;
  final String role; // 'admin' | 'member'

  factory GroupMember.fromMap(String uid, Map<String, dynamic> map) {
    return GroupMember(
      uid: uid,
      displayName: map['displayName'] as String? ?? 'Member',
      role: map['role'] as String? ?? 'member',
    );
  }

  Map<String, dynamic> toMap() => {'displayName': displayName, 'role': role};
}

class ShopperStatus {
  const ShopperStatus({required this.uid, required this.displayName});

  final String uid;
  final String displayName;

  factory ShopperStatus.fromMap(String uid, Map<String, dynamic> map) {
    return ShopperStatus(
      uid: uid,
      displayName: map['displayName'] as String? ?? 'Someone',
    );
  }
}

/// Whether [uid] is a 'viewer' in [group] — viewers can see a group's list
/// and pantry but not change them.
bool isViewerRole(Group? group, String? uid) {
  if (group == null || uid == null) return false;
  return group.members.any((m) => m.uid == uid && m.role == 'viewer');
}

/// The household's paid-plan state — written only by the Cloudflare Worker
/// (via its admin Firestore identity) after verifying a real Play Billing
/// purchase; see firestore.rules, which blocks ordinary clients from
/// touching this field. `status`/`expiresAt` are both checked (not just
/// one) so a client clock skew or a stale `active` from before an
/// unresolved expiry can't fool [isGroupSubscribed].
class GroupSubscription {
  const GroupSubscription({
    required this.status,
    required this.plan,
    required this.expiresAt,
  });

  final String status; // 'none' | 'active' | 'expired'
  final String? plan; // 'monthly' | 'yearly'
  final DateTime? expiresAt;

  factory GroupSubscription.fromMap(Map<String, dynamic> map) {
    return GroupSubscription(
      status: map['status'] as String? ?? 'none',
      plan: map['plan'] as String?,
      expiresAt: (map['expiresAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// A household's own "bring your own key" AI configuration — the key
/// itself never lives here (see `groups/{groupId}/secrets/byok`, which no
/// client can read); this is just enough metadata for the UI to show
/// what's configured.
class AiConfig {
  const AiConfig({required this.provider, required this.model});

  final String? provider; // 'groq' | 'openai' | null (not configured)
  final String? model; // null = auto-pick

  factory AiConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const AiConfig(provider: null, model: null);
    return AiConfig(
      provider: map['provider'] as String?,
      model: map['model'] as String?,
    );
  }
}

class Group {
  const Group({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.members,
    this.shoppingNow = const [],
    this.subscription,
    this.aiConfig = const AiConfig(provider: null, model: null),
  });

  final String id;
  final String name;
  final String inviteCode;
  final List<GroupMember> members;
  final List<ShopperStatus> shoppingNow;
  final GroupSubscription? subscription;
  final AiConfig aiConfig;

  factory Group.fromMap(String id, Map<String, dynamic> map) {
    final membersMap = (map['members'] as Map<String, dynamic>? ?? {});
    final shoppingMap = (map['shoppingNow'] as Map<String, dynamic>? ?? {});
    final subscriptionMap = map['subscription'] as Map<String, dynamic>?;
    return Group(
      id: id,
      name: map['name'] as String? ?? 'My Home',
      inviteCode: map['inviteCode'] as String? ?? '',
      members: membersMap.entries
          .map(
            (e) => GroupMember.fromMap(e.key, e.value as Map<String, dynamic>),
          )
          .toList(),
      shoppingNow: shoppingMap.entries
          .map(
            (e) => ShopperStatus.fromMap(e.key, e.value as Map<String, dynamic>),
          )
          .toList(),
      subscription: subscriptionMap == null ? null : GroupSubscription.fromMap(subscriptionMap),
      aiConfig: AiConfig.fromMap(map['aiConfig'] as Map<String, dynamic>?),
    );
  }
}

/// Whether [group]'s household currently has an active paid subscription —
/// checks both the status flag and the actual expiry, so a doc that's
/// merely stale (not yet re-verified) past its own expiry date doesn't
/// count as subscribed.
bool isGroupSubscribed(Group? group) {
  final sub = group?.subscription;
  if (sub == null || sub.status != 'active') return false;
  final expiresAt = sub.expiresAt;
  return expiresAt != null && expiresAt.isAfter(DateTime.now());
}
