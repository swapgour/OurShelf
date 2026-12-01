import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app.dart';
import '../../data/category_style.dart';
import '../../data/providers.dart';
import '../../data/shopping_item.dart';

/// Browse what was actually bought in a past month, one category at a
/// time — the "Bought" section on the main list only ever shows the
/// current month, so this is where last month's (or any earlier month's)
/// purchases live. Defaults to last month, since that's almost always
/// what you're checking for here.
class PurchaseHistoryScreen extends ConsumerStatefulWidget {
  const PurchaseHistoryScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<PurchaseHistoryScreen> createState() => _PurchaseHistoryScreenState();
}

class _PurchaseHistoryScreenState extends ConsumerState<PurchaseHistoryScreen> {
  late DateTime _selectedMonth = _previousMonth(DateTime.now());

  static DateTime _previousMonth(DateTime d) => DateTime(d.year, d.month - 1);

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  void _goToPreviousMonth() {
    setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1));
  }

  void _goToNextMonth() {
    if (_isCurrentMonth) return;
    setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1));
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(shoppingItemsProvider(widget.groupId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase history'),
        flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: royalHeaderGradient)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(onPressed: _goToPreviousMonth, icon: const Icon(Icons.chevron_left)),
                Text(
                  DateFormat('MMMM yyyy').format(_selectedMonth),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                IconButton(
                  onPressed: _isCurrentMonth ? null : _goToNextMonth,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: itemsAsync.when(
              data: (items) {
                final bought = items.where((i) {
                  final boughtAt = i.boughtAt;
                  return i.status == ItemStatus.bought &&
                      boughtAt != null &&
                      boughtAt.year == _selectedMonth.year &&
                      boughtAt.month == _selectedMonth.month;
                }).toList();

                if (bought.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No purchases recorded in ${DateFormat('MMMM yyyy').format(_selectedMonth)}.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ourShelfTextSecondary),
                      ),
                    ),
                  );
                }

                final byCategory = <String, List<ShoppingItem>>{};
                for (final item in bought) {
                  byCategory.putIfAbsent(item.category, () => []).add(item);
                }
                final categories = byCategory.keys.toList()
                  ..sort((a, b) => byCategory[b]!.length.compareTo(byCategory[a]!.length));

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: categories.length,
                  itemBuilder: (context, i) {
                    final category = categories[i];
                    final categoryItems = byCategory[category]!;
                    final total = categoryItems.fold<double>(0, (acc, item) => acc + (item.price ?? 0));
                    final color = colorForCategory(category);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(iconForCategory(category), color: color),
                        ),
                        title: Text(category, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${categoryItems.length} purchase${categoryItems.length == 1 ? '' : 's'}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('₹${total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            const Icon(Icons.chevron_right, size: 18),
                          ],
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => _ConsolidatedCategoryTable(
                              category: category,
                              month: _selectedMonth,
                              items: categoryItems,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Could not load purchase history: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

/// One consolidated row — every purchase of the same product in the month
/// added together, rather than one row per individual purchase (e.g. two
/// separate 1kg guava buys become one "Guava · 2 kg · ₹180" row).
class _ConsolidatedRow {
  const _ConsolidatedRow({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.amount,
  });

  final String name;
  final num quantity;
  final String unit;
  final double amount;
}

List<_ConsolidatedRow> _consolidate(List<ShoppingItem> items) {
  final byName = <String, List<ShoppingItem>>{};
  for (final item in items) {
    byName.putIfAbsent(item.name.trim().toLowerCase(), () => []).add(item);
  }
  final rows = byName.values.map((group) {
    final quantity = group.fold<num>(0, (acc, i) => acc + (num.tryParse(i.quantity) ?? 0));
    final amount = group.fold<double>(0, (acc, i) => acc + (i.price ?? 0));
    return _ConsolidatedRow(name: group.first.name, quantity: quantity, unit: group.first.unit, amount: amount);
  }).toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return rows;
}

String _formatQuantity(num q) => q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toString();

class _ConsolidatedCategoryTable extends StatelessWidget {
  const _ConsolidatedCategoryTable({
    required this.category,
    required this.month,
    required this.items,
  });

  final String category;
  final DateTime month;
  final List<ShoppingItem> items;

  @override
  Widget build(BuildContext context) {
    final rows = _consolidate(items);
    final grandTotal = rows.fold<double>(0, (acc, r) => acc + r.amount);

    return Scaffold(
      appBar: AppBar(
        title: Text('$category — ${DateFormat('MMMM yyyy').format(month)}'),
        flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: royalHeaderGradient)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${rows.length} product${rows.length == 1 ? '' : 's'} · total ₹${grandTotal.toStringAsFixed(0)}',
              style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(ourShelfSeed.withValues(alpha: 0.08)),
                    columns: const [
                      DataColumn(label: Text('S.No')),
                      DataColumn(label: Text('Name')),
                      DataColumn(label: Text('Quantity')),
                      DataColumn(label: Text('Amount')),
                    ],
                    rows: [
                      for (var i = 0; i < rows.length; i++)
                        DataRow(
                          cells: [
                            DataCell(Text('${i + 1}')),
                            DataCell(Text(rows[i].name)),
                            DataCell(Text('${_formatQuantity(rows[i].quantity)} ${rows[i].unit}')),
                            DataCell(Text('₹${rows[i].amount.toStringAsFixed(0)}')),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
