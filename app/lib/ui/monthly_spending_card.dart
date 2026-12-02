import '../domain/spending_comparison.dart';

import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import 'design.dart';

/// Real spending only: personal costs and paid bills less received refunds.
/// Principal, transfers, unpaid bills and valuation changes never enter it.
class MonthlySpendingCard extends StatefulWidget {
  const MonthlySpendingCard({
    super.key,
    required this.controller,
    required this.month,
  });
  final FinanceController controller;
  final String month;
  @override
  State<MonthlySpendingCard> createState() => _MonthlySpendingCardState();
}

class _MonthlySpendingCardState extends State<MonthlySpendingCard> {
  String? _selected;
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final parts =
        [
            for (final cat in c.state.categories.values)
              (
                id: cat.id,
                name: cat.name,
                amount: c.state.categorySpentForMonth(cat.id, widget.month),
                color: _color(cat.colorHex),
                icon: cat.id == 'cat_food'
                    ? Icons.restaurant_rounded
                    : cat.id == 'cat_shopping'
                    ? Icons.shopping_bag_outlined
                    : Icons.category_outlined,
              ),
            (
              id: 'uncategorized',
              name: 'Uncategorized',
              amount: c.state.categorySpentForMonth(null, widget.month),
              color: HisaabColors.mango,
              icon: Icons.receipt_long_outlined,
            ),
          ].where((p) => p.amount != BigInt.zero).toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
    final total = parts.fold(BigInt.zero, (sum, p) => sum + p.amount);
    final positive = parts.where((p) => p.amount > BigInt.zero).toList();
    final selected = parts.where((p) => p.id == _selected).firstOrNull;
    final hidden = c.hideAmounts;
    final comparison = spendingComparison(
      c.state,
      widget.month,
      DateTime.now(),
    );
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (comparison != null && !hidden) ...[
            Text(
              'First ${comparison.days} days: ${money(c, (comparison.current - comparison.previous).abs())} '
              '${comparison.current >= comparison.previous ? 'more' : 'less'} than the same days last month.',
            ),
            const SizedBox(height: 14),
          ],
          if (parts.isEmpty) ...[
            const Icon(Icons.donut_large_rounded, size: 48),
            const SizedBox(height: 12),
            Text(
              'A fresh month.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Your spending will appear here.',
              textAlign: TextAlign.center,
            ),
          ] else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      selected?.name ?? 'Spent this month',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      money(c, selected?.amount ?? total),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (parts.any((p) => p.amount < BigInt.zero))
                      const Text(
                        'Net of received refunds',
                        style: TextStyle(fontSize: 12),
                      ),
                  ],
                );
                final chart = hidden || positive.length < 2
                    ? SizedBox.square(
                        dimension: 112,
                        child: Icon(
                          hidden
                              ? Icons.visibility_off_outlined
                              : positive.isEmpty
                              ? Icons.undo_rounded
                              : positive.single.icon,
                          size: 38,
                        ),
                      )
                    : TweenAnimationBuilder<double>(
                        tween: Tween(begin: .92, end: 1),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 320),
                        builder: (context, value, child) =>
                            Transform.scale(scale: value, child: child),
                        child: HoldingsRing(
                          values: positive.map((p) => p.amount).toList(),
                          colors: positive.map((p) => p.color).toList(),
                          label: 'Positive category spending. Exact amounts are listed below.',
                        ),
                      );
                if (constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: chart),
                      const SizedBox(height: 16),
                      details,
                    ],
                  );
                }
                return Row(
                  children: [
                    chart,
                    const SizedBox(width: 20),
                    Expanded(child: details),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            for (final part in parts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  selected: _selected == part.id,
                  child: Material(
                    color: _selected == part.id
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(
                        () => _selected = _selected == part.id ? null : part.id,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: part.color,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                part.icon,
                                color: HisaabColors.ink,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(part.name)),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                money(c, part.amount),
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Color _color(String hex) {
    final parsed = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return parsed == null ? HisaabColors.mint : Color(parsed | 0xFF000000);
  }
}
