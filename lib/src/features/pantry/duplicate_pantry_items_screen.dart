import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../data/pantry_duplicates.dart';
import '../../data/pantry_item.dart';
import '../../data/providers.dart';

/// Reviews groups of pantry items [findDuplicateGroups] flags as likely the
/// same product typed differently, and lets the user merge each group with
/// one tap — or dismiss it if they're genuinely different items. Nothing
/// merges without that tap.
class DuplicatePantryItemsScreen extends ConsumerStatefulWidget {
  const DuplicatePantryItemsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<DuplicatePantryItemsScreen> createState() => _DuplicatePantryItemsScreenState();
}

class _DuplicatePantryItemsScreenState extends ConsumerState<DuplicatePantryItemsScreen> {
  // Keyed by the group's sorted item ids, so a dismissed group stays
  // dismissed for the rest of this visit even though it's recomputed from
  // the live item list on every rebuild.
  final Set<String> _dismissed = {};
  bool _merging = false;

  String _keyFor(List<PantryItem> group) => (group.map((i) => i.id).toList()..sort()).join(',');

  Future<void> _merge(List<PantryItem> group, PantryItem canonical) async {
    setState(() => _merging = true);
    try {
      await ref.read(pantryRepositoryProvider).mergeItems(
        groupId: widget.groupId,
        items: group,
        canonicalName: canonical.name,
        category: canonical.category,
        unit: canonical.unit,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Merged into "${canonical.name}"')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not merge: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _merging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(pantryItemsProvider(widget.groupId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Possible duplicates'),
        flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: royalHeaderGradient)),
      ),
      body: itemsAsync.when(
        data: (items) {
          final groups = findDuplicateGroups(items)
              .where((g) => !_dismissed.contains(_keyFor(g)))
              .toList();
          if (groups.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  items.isEmpty
                      ? 'Nothing in Pantry yet.'
                      : 'No likely duplicates found — every item looks distinct.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ourShelfTextSecondary),
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: groups.length,
            itemBuilder: (context, i) => _DuplicateGroupCard(
              group: groups[i],
              busy: _merging,
              onMerge: (canonical) => _merge(groups[i], canonical),
              onDismiss: () => setState(() => _dismissed.add(_keyFor(groups[i]))),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load Pantry: $e')),
      ),
    );
  }
}

class _DuplicateGroupCard extends StatefulWidget {
  const _DuplicateGroupCard({
    required this.group,
    required this.busy,
    required this.onMerge,
    required this.onDismiss,
  });

  final List<PantryItem> group;
  final bool busy;
  final ValueChanged<PantryItem> onMerge;
  final VoidCallback onDismiss;

  @override
  State<_DuplicateGroupCard> createState() => _DuplicateGroupCardState();
}

class _DuplicateGroupCardState extends State<_DuplicateGroupCard> {
  late PantryItem _canonical = suggestedCanonical(widget.group);

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final totalPurchased = group.fold<num>(0, (acc, i) => acc + i.totalPurchased);
    final totalAmount = group.fold<num>(0, (acc, i) => acc + i.totalAmount);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RadioGroup<String>(
              groupValue: _canonical.id,
              onChanged: widget.busy
                  ? (_) {}
                  : (id) => setState(
                      () => _canonical = group.firstWhere((i) => i.id == id),
                    ),
              child: Column(
                children: [
                  for (final item in group)
                    RadioListTile<String>(
                      value: item.id,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${item.category} · ${item.totalPurchased} ${item.unit} total · ₹${item.totalAmount.toStringAsFixed(0)}',
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Merging keeps "${_canonical.name}" as the name and category, '
              'and adds up to $totalPurchased ${_canonical.unit} total · ₹${totalAmount.toStringAsFixed(0)} spent.',
              style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: widget.busy ? null : widget.onDismiss,
                  child: const Text("Not duplicates"),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: widget.busy ? null : () => widget.onMerge(_canonical),
                  child: Text('Merge ${group.length} into this'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
