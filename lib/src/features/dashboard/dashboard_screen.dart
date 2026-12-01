import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app.dart';
import '../../data/category_style.dart';
import '../../data/group.dart';
import '../../data/providers.dart';
import '../../data/shopping_item.dart';
import '../../widgets/motion.dart';

/// The "where did the money go" screen: a touch-interactive pie chart of
/// spend by category plus the headline numbers, all scoped to one month at
/// a time (defaulting to the current month, with arrows to browse past
/// months) — the royal-themed home for expense analytics.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(shoppingItemsProvider(groupId));
    final group = ref.watch(groupStreamProvider(groupId)).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(gradient: royalHeaderGradient),
        ),
      ),
      body: itemsAsync.when(
        data: (items) => _DashboardBody(items: items, members: group?.members ?? const []),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load the dashboard: $e')),
      ),
    );
  }
}

class _DashboardBody extends StatefulWidget {
  const _DashboardBody({required this.items, required this.members});

  final List<ShoppingItem> items;
  final List<GroupMember> members;

  @override
  State<_DashboardBody> createState() => _DashboardBodyState();
}

class _DashboardBodyState extends State<_DashboardBody> {
  int? _touchedIndex;
  // null = "All" members.
  String? _selectedPayer;
  // The month this whole screen is scoped to — everything below (pie
  // chart, totals, "By category") is filtered to purchases made in this
  // calendar month, so a new month always starts fresh at ₹0 instead of
  // silently folding every past month's spending into the same totals.
  // Normalized to the 1st so month-arithmetic below stays simple.
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  void _goToPreviousMonth() {
    setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1));
  }

  void _goToNextMonth() {
    if (_isCurrentMonth) return; // never navigate into the future
    setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1));
  }

  bool _inSelectedMonth(ShoppingItem item) {
    final boughtAt = item.boughtAt;
    return boughtAt != null &&
        boughtAt.year == _selectedMonth.year &&
        boughtAt.month == _selectedMonth.month;
  }
  // Categories excluded from the pie chart and the headline totals — e.g.
  // hide "House EMI" to see what's spent without it. The full "By category"
  // list below still shows a hidden category (dimmed, with its toggle) so
  // it can be switched back on; only the chart/totals omit it.
  final Set<String> _disabledCategories = {};

  // Reused across rebuilds rather than built inline in `build()` — a
  // `TweenAnimationBuilder` restarts its animation whenever it's given a
  // *new* Tween object (Tween has no `==` override, so even an identical
  // begin/end looks "changed"). Without this, every setState from the pie
  // chart's own touch callback below would replay this pop-in and the
  // percent bars' fill-in from scratch, looking like the whole screen
  // refreshed.
  static final Tween<double> _popInTween = Tween(begin: 0, end: 1);
  final Map<String, Tween<double>> _percentTweens = {};

  Tween<double> _percentTween(String category, double fraction) {
    final cached = _percentTweens[category];
    if (cached != null && cached.end == fraction) return cached;
    return _percentTweens[category] = Tween(begin: 0, end: fraction);
  }

  @override
  Widget build(BuildContext context) {
    final allPaidEver = widget.items
        .where((i) => i.status == ItemStatus.bought && i.price != null)
        .toList();
    final allPaid = allPaidEver.where(_inSelectedMonth).toList();

    final monthSwitcher = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _goToPreviousMonth,
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            DateFormat('MMMM yyyy').format(_selectedMonth),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          IconButton(
            onPressed: _isCurrentMonth ? null : _goToNextMonth,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );

    // Every group member, plus any past payer not currently a member (so a
    // removed/renamed member's old purchases are still filterable) — shown
    // whenever there's more than one person to choose between, even if only
    // one of them has actually paid for anything yet.
    final payers = <String>{
      for (final m in widget.members) m.displayName,
      for (final item in allPaid) item.paidByName ?? item.addedByName,
    }.toList()..sort();

    final paid = _selectedPayer == null
        ? allPaid
        : allPaid.where((i) => (i.paidByName ?? i.addedByName) == _selectedPayer).toList();

    final filterBar = payers.length > 1
        ? Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _PayerChip(
                    label: 'All',
                    selected: _selectedPayer == null,
                    onTap: () => setState(() => _selectedPayer = null),
                  ),
                  for (final payer in payers) ...[
                    const SizedBox(width: 8),
                    _PayerChip(
                      label: payer,
                      selected: _selectedPayer == payer,
                      onTap: () => setState(() => _selectedPayer = payer),
                    ),
                  ],
                ],
              ),
            ),
          )
        : null;

    if (paid.isEmpty) {
      return Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: monthSwitcher),
          if (filterBar != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 0), child: filterBar),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _selectedPayer != null
                      ? '$_selectedPayer hasn\'t paid for anything in ${DateFormat('MMMM yyyy').format(_selectedMonth)}.'
                      : _isCurrentMonth
                          ? 'No priced purchases yet this month. Mark items bought with a '
                              'price to see your spending breakdown here.'
                          : 'No priced purchases in ${DateFormat('MMMM yyyy').format(_selectedMonth)}.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Every category's total, regardless of enable/disable — the source
    // for the "By category" list (so a disabled one still shows, dimmed,
    // with its toggle) and for that list's percentages, which stay stable
    // no matter what's toggled.
    final byCategoryAll = <String, double>{};
    for (final item in paid) {
      byCategoryAll[item.category] = (byCategoryAll[item.category] ?? 0) + item.price!;
    }
    final grandTotal = byCategoryAll.values.fold(0.0, (a, b) => a + b);
    final allEntries = byCategoryAll.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Only enabled categories feed the headline totals and the pie chart.
    final activePaid = paid.where((i) => !_disabledCategories.contains(i.category)).toList();

    // `paid`/`activePaid` are already scoped to `_selectedMonth`, so this
    // total IS that month's spend — no separate "this month" figure needed.
    double total = 0;
    final byCategory = <String, double>{};
    for (final item in activePaid) {
      final price = item.price!;
      total += price;
      byCategory[item.category] = (byCategory[item.category] ?? 0) + price;
    }

    // "Projected" only makes sense while the month is still in progress —
    // for a past, fully-elapsed month there's nothing left to project, so
    // that tile shows the daily average instead.
    final daysInSelectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final secondTileLabel = _isCurrentMonth ? 'Projected / month' : 'Daily average';
    final daysElapsed = DateTime.now().day;
    final secondTileValue = _isCurrentMonth
        ? (daysElapsed > 0 ? total / daysElapsed * daysInSelectedMonth : total)
        : (daysInSelectedMonth > 0 ? total / daysInSelectedMonth : 0.0);

    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCategory = entries.isNotEmpty ? entries.first : null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        monthSwitcher,
        ?filterBar,
        Row(
          children: [
            Expanded(
              child: FadeSlideIn(
                child: _StatTile(
                  label: 'Spent in ${DateFormat('MMMM').format(_selectedMonth)}',
                  numericValue: total,
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FadeSlideIn(
                delay: const Duration(milliseconds: 60),
                child: _StatTile(
                  label: 'Purchases',
                  value: '${paid.length}',
                  icon: Icons.receipt_long_outlined,
                  valueFontSize: 20,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: _StatTile(
                  label: secondTileLabel,
                  numericValue: secondTileValue,
                  icon: Icons.trending_up,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FadeSlideIn(
                delay: const Duration(milliseconds: 180),
                child: _StatTile(
                  label: 'Top category',
                  value: topCategory?.key ?? '-',
                  icon: Icons.workspace_premium_outlined,
                  valueFontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FadeSlideIn(
          delay: const Duration(milliseconds: 220),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            decoration: BoxDecoration(
              color: ourShelfCard,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4A148C).withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Spend by category',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                TweenAnimationBuilder<double>(
                  tween: _popInTween,
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutBack,
                  builder: (context, pop, child) =>
                      Transform.scale(scale: pop, child: child),
                  child: entries.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            'All categories are hidden — switch one back on below to see it here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: ourShelfTextSecondary),
                          ),
                        )
                      : AspectRatio(
                    aspectRatio: 1.25,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 56,
                            pieTouchData: PieTouchData(
                              touchCallback: (event, response) {
                                setState(() {
                                  if (!event.isInterestedForInteractions ||
                                      response == null ||
                                      response.touchedSection == null) {
                                    _touchedIndex = null;
                                    return;
                                  }
                                  _touchedIndex = response
                                      .touchedSection!
                                      .touchedSectionIndex;
                                });
                              },
                            ),
                            sections: List.generate(entries.length, (i) {
                              final entry = entries[i];
                              final isTouched = i == _touchedIndex;
                              final percent = entry.value / total * 100;
                              return PieChartSectionData(
                                value: entry.value,
                                color: colorForCategory(entry.key),
                                radius: isTouched ? 66 : 58,
                                title: percent >= 6
                                    ? '${percent.toStringAsFixed(0)}%'
                                    : '',
                                titleStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                titlePositionPercentageOffset: 0.6,
                              );
                            }),
                          ),
                          duration: const Duration(milliseconds: 250),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _touchedIndex != null &&
                                      _touchedIndex! < entries.length
                                  ? '₹${entries[_touchedIndex!].value.toStringAsFixed(0)}'
                                  : '₹${total.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: ourShelfSeed,
                              ),
                            ),
                            Text(
                              _touchedIndex != null &&
                                      _touchedIndex! < entries.length
                                  ? entries[_touchedIndex!].key
                                  : 'Total',
                              style: TextStyle(
                                fontSize: 12,
                                color: ourShelfTextSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'By category',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...List.generate(allEntries.length, (i) {
          final entry = allEntries[i];
          final percent = grandTotal == 0 ? 0.0 : entry.value / grandTotal * 100;
          final color = colorForCategory(entry.key);
          final enabled = !_disabledCategories.contains(entry.key);
          return FadeSlideIn(
            delay: Duration(milliseconds: 260 + i * 50),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Opacity(
                opacity: enabled ? 1 : 0.4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _showCategoryDetail(context, entry.key, entry.value),
                            child: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(
                                  iconForCategory(entry.key),
                                  size: 16,
                                  color: ourShelfTextSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    entry.key,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  '₹${entry.value.toStringAsFixed(0)}',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 42,
                                  child: Text(
                                    '${percent.toStringAsFixed(0)}%',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(color: ourShelfTextSecondary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Transform.scale(
                          scale: 0.75,
                          child: Switch(
                            value: enabled,
                            onChanged: (v) => setState(() {
                              if (v) {
                                _disabledCategories.remove(entry.key);
                              } else {
                                _disabledCategories.add(entry.key);
                              }
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: _percentTween(entry.key, percent / 100),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (context, fraction, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: fraction,
                          minHeight: 6,
                          backgroundColor: color.withValues(alpha: 0.12),
                          valueColor: AlwaysStoppedAnimation(color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showCategoryDetail(BuildContext context, String category, double categoryTotal) {
    final allPaid = widget.items
        .where((i) => i.status == ItemStatus.bought && i.price != null)
        .where(_inSelectedMonth)
        .toList();
    final paid = _selectedPayer == null
        ? allPaid
        : allPaid.where((i) => (i.paidByName ?? i.addedByName) == _selectedPayer).toList();
    final items = paid.where((i) => i.category == category).toList()
      ..sort((a, b) => (b.boughtAt ?? DateTime(0)).compareTo(a.boughtAt ?? DateTime(0)));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CategoryDetailSheet(category: category, total: categoryTotal, items: items),
    );
  }
}

/// One "All" / member-name pill in the Dashboard's payer filter bar.
class _PayerChip extends StatelessWidget {
  const _PayerChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF4A148C) : ourShelfCard,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? Colors.transparent : ourShelfBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : ourShelfTextSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.icon,
    this.value,
    this.numericValue,
    this.valueFontSize = 20,
  }) : assert(value != null || numericValue != null);

  final String label;
  final String? value;
  final double? numericValue;
  final IconData icon;
  final double valueFontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4A148C), Color(0xFF6A1B9A)],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4A148C).withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PulseIcon(child: Icon(icon, color: const Color(0xFFC9A227), size: 20)),
          const SizedBox(height: 10),
          numericValue != null
              ? CountUpText(
                  value: numericValue!,
                  prefix: '₹',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: valueFontSize,
                  ),
                )
              : Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: valueFontSize,
                  ),
                ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Lists every purchase that makes up one category's slice of the pie —
/// opened by tapping a row in "By category".
class _CategoryDetailSheet extends StatelessWidget {
  const _CategoryDetailSheet({required this.category, required this.total, required this.items});

  final String category;
  final double total;
  final List<ShoppingItem> items;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(iconForCategory(category), color: colorForCategory(category)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    category,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
                Text(
                  '₹${total.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ],
            ),
            Text(
              '${items.length} purchase${items.length == 1 ? '' : 's'}',
              style: TextStyle(color: ourShelfTextSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
              child: items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('No purchases found.'),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final item = items[i];
                        final boughtAt = item.boughtAt;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      [
                                        if (boughtAt != null) DateFormat('d MMM yyyy').format(boughtAt),
                                        item.paidByName ?? item.addedByName,
                                      ].join(' · '),
                                      style: TextStyle(color: ourShelfTextSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '₹${item.price!.toStringAsFixed(0)}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
