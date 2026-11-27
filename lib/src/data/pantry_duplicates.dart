// Finds pantry items that are probably the same real-world product typed
// differently — "Coriander", "CORIANDER LEAF" and "Coriander Leaves" all
// landing as separate rows instead of one. Pantry entries are keyed by a
// normalized form of their name (see PantryRepository._idFor), which
// already folds case/punctuation/whitespace — but it can't know that
// "Coriander" and "Coriander Leaves" are the same thing, since those are
// genuinely different strings. This reuses the fuzzy name-similarity
// already built for product categorization to flag likely duplicates for
// the user to review — it never merges anything on its own.
import 'categorization_service.dart' show productNameSimilarity;
import 'pantry_item.dart';

/// How similar two names must be (see [productNameSimilarity]) to be
/// flagged as possibly the same item. Higher than the 0.72 used for
/// category guessing — a wrong category guess just needs a tap to correct,
/// but a wrong merge combines two items' purchase history, so this errs
/// safer. Still only ever a *suggestion*: the caller always has the user
/// confirm before anything is actually merged.
const duplicateMatchThreshold = 0.8;

/// Groups of 2+ items likely to be the same product, largest group first.
/// Not restricted to matching categories — two duplicate entries created at
/// different times are just as likely to have landed in different
/// categories as the same one, and the human review step is the real
/// safety net here, not this heuristic.
List<List<PantryItem>> findDuplicateGroups(List<PantryItem> items) {
  final parent = List<int>.generate(items.length, (i) => i);
  int find(int i) {
    if (parent[i] != i) parent[i] = find(parent[i]);
    return parent[i];
  }

  void union(int a, int b) {
    final ra = find(a), rb = find(b);
    if (ra != rb) parent[ra] = rb;
  }

  for (var i = 0; i < items.length; i++) {
    for (var j = i + 1; j < items.length; j++) {
      if (productNameSimilarity(items[i].name, items[j].name) >= duplicateMatchThreshold) {
        union(i, j);
      }
    }
  }

  final clusters = <int, List<PantryItem>>{};
  for (var i = 0; i < items.length; i++) {
    clusters.putIfAbsent(find(i), () => []).add(items[i]);
  }
  final groups = clusters.values.where((g) => g.length > 1).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return groups;
}

/// The item to default to as the merged entry's name — whichever variant
/// has actually been bought the most, tie-broken by the shortest name
/// (prefers "Coriander" over "Leafy Coriander Bunch").
PantryItem suggestedCanonical(List<PantryItem> group) {
  final sorted = [...group]..sort((a, b) {
    final byPurchases = b.totalPurchased.compareTo(a.totalPurchased);
    if (byPurchases != 0) return byPurchases;
    return a.name.length.compareTo(b.name.length);
  });
  return sorted.first;
}
