import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../domain/models.dart';
import '../domain/ledger_engine.dart';
import '../domain/money.dart';
import 'design.dart';

class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key, required this.controller});
  final FinanceController controller;
  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class BudgetOverview extends StatelessWidget {
  const BudgetOverview({super.key, required this.controller});
  final FinanceController controller;
  @override
  Widget build(BuildContext context) {
    final month = FinanceController.today().substring(0, 7);
    final budgets = controller.state
        .budgetsForMonth(month)
        .where((b) => b.limitMinor != null)
        .take(3)
        .toList();
    if (budgets.isEmpty) {
      return Text(
        'Set a category limit to see your monthly progress here.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final budget in budgets)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  budget.category.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '${money(controller, budget.spentMinor)} of ${money(controller, budget.limitMinor!)}',
                ),
                if (!controller.hideAmounts) ...[
                  const SizedBox(height: 8),
                  HisaabProgress(
                    value:
                        MoneyCodec.ratioBasisPoints(
                          budget.spentMinor,
                          budget.limitMinor!,
                        ).clamp(0, 10000) /
                        10000,
                    height: 6,
                    color: budget.isOverBudget
                        ? Theme.of(context).colorScheme.error
                        : null,
                    label: '${budget.category.name} monthly progress',
                  ),
                ],
                if (budget.isOverBudget)
                  Text(
                    '${money(controller, budget.excessMinor)} over',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BudgetsPageState extends State<BudgetsPage> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  FinanceController get c => widget.controller;
  String get monthKey =>
      '${_month.year.toString().padLeft(4, '0')}-${_month.month.toString().padLeft(2, '0')}';
  String get monthLabel =>
      '${const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][_month.month - 1]} ${_month.year}';

  Future<void> _edit(SpendingCategory category) async {
    final currency = c.state.currencyCode;
    final month = monthKey;
    final current = c.state.effectiveBudgetLimitForMonth(category.id, month);
    var expectedVersion = c.budgetVersion(category.id);
    final initialText = current == null
        ? ''
        : MoneyCodec.toDecimalString(current);
    final key = GlobalKey<FormState>();
    final operationId = FinanceController.newId();
    var future = true;
    var busy = false;
    var stale = false;
    String? error;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DialogTextDraft(
        initialText: initialText,
        builder: (context, text) => StatefulBuilder(
          builder: (context, update) => PopScope(
            canPop: !busy,
            child: AlertDialog(
              title: Text('${category.name} limit'),
              content: SingleChildScrollView(
                child: Form(
                  key: key,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(monthLabel),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const Key('budget-limit'),
                        controller: text,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Monthly limit',
                          prefixText: '$currency ',
                        ),
                        validator: (v) {
                          try {
                            MoneyCodec.parseMinorUnits(v ?? '');
                            return null;
                          } on MoneyParseException catch (e) {
                            return e.message;
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: future,
                        title: const Text('Repeat in future months'),
                        subtitle: Text(
                          future
                              ? 'This month and future months'
                              : 'This month only',
                        ),
                        onChanged: busy
                            ? null
                            : (value) => update(() => future = value),
                      ),
                      const Text(
                        'Spending starts fresh each month. No rollover.',
                      ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (stale)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            if (!await confirmReloadDraft(context) ||
                                !context.mounted) {
                              return;
                            }
                            final latest = c.state.effectiveBudgetLimitForMonth(
                              category.id,
                              month,
                            );
                            update(() {
                              expectedVersion = c.budgetVersion(category.id);
                              text.text = latest == null
                                  ? ''
                                  : MoneyCodec.toDecimalString(latest);
                              future = true;
                              stale = false;
                              error = null;
                            });
                          },
                    child: const Text('Review latest details'),
                  ),
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (!key.currentState!.validate()) return;
                          update(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            await c.setBudget(
                              currencyCode: currency,
                              operationId: operationId,
                              categoryId: category.id,
                              month: month,
                              limit: MoneyCodec.parseMinorUnits(text.text),
                              futureMonths: future,
                              expectedVersion: expectedVersion,
                            );
                            if (context.mounted) {
                              showSaved(context);
                              Navigator.pop(context);
                            }
                          } catch (e) {
                            if (context.mounted) {
                              update(() {
                                busy = false;
                                stale =
                                    e is DomainValidationException &&
                                    e.code == 'stale_edit';
                                error = e is DomainValidationException
                                    ? e.message
                                    : 'Could not save. Your limit is still here.';
                              });
                            }
                          }
                        },
                  child: Text(busy ? 'Saving…' : 'Save limit'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addCategory() async {
    final operationId = FinanceController.newId();
    final key = GlobalKey<FormState>();
    var busy = false;
    String? error;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DialogTextDraft(
        builder: (context, text) => StatefulBuilder(
          builder: (context, update) => PopScope(
            canPop: !busy,
            child: AlertDialog(
              title: const Text('New category'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Form(
                      key: key,
                      child: TextFormField(
                        key: const Key('category-name'),
                        controller: text,
                        maxLength: 40,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Name'),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Enter a category name.'
                            : c.state.categories.values.any(
                                (cat) =>
                                    cat.name.toLowerCase() ==
                                    v!.trim().toLowerCase(),
                              )
                            ? 'This category already exists.'
                            : null,
                      ),
                    ),
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (!key.currentState!.validate()) return;
                          update(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            await c.addCategory(
                              operationId: operationId,
                              name: text.text,
                            );
                            if (context.mounted) {
                              showSaved(context);
                              Navigator.pop(context);
                            }
                          } catch (_) {
                            if (context.mounted) {
                              update(() {
                                busy = false;
                                error = 'Could not save. Please try again.';
                              });
                            }
                          }
                        },
                  child: Text(busy ? 'Saving…' : 'Add category'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final categories = c.state.categories.values
          .where(
            (cat) =>
                !cat.archived ||
                c.state.categorySpentForMonth(cat.id, monthKey) != BigInt.zero,
          )
          .toList();
      final uncategorized = c.state.categorySpentForMonth(null, monthKey);
      return Scaffold(
        appBar: AppBar(title: const Text('Budgets')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: _month.year <= 1900 && _month.month == 1
                      ? null
                      : () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month - 1),
                        ),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    monthLabel,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: _month.year >= 2100 && _month.month == 12
                      ? null
                      : () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month + 1),
                        ),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'A little direction for everyday spending. Going over never blocks an entry.',
            ),
            const SizedBox(height: 24),
            for (final cat in categories)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _BudgetCard(
                  controller: c,
                  category: cat,
                  month: monthKey,
                  onEdit: cat.archived ? null : () => _edit(cat),
                ),
              ),
            if (uncategorized != BigInt.zero)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Uncategorized spending'),
                subtitle: Text(money(c, uncategorized)),
              ),
            TextButton.icon(
              onPressed: _addCategory,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New category'),
            ),
          ],
        ),
      );
    },
  );
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.controller,
    required this.category,
    required this.month,
    this.onEdit,
  });
  final FinanceController controller;
  final SpendingCategory category;
  final String month;
  final VoidCallback? onEdit;
  @override
  Widget build(BuildContext context) {
    final limit = controller.state.effectiveBudgetLimitForMonth(
      category.id,
      month,
    );
    final spent = controller.state.categorySpentForMonth(category.id, month);
    final over = limit != null && spent > limit;
    final progress = limit == null
        ? 0.0
        : MoneyCodec.ratioBasisPoints(spent, limit).clamp(0, 10000) / 10000;
    final color = over
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HisaabEmblem(
                category.id == 'cat_food'
                    ? Icons.restaurant_rounded
                    : category.id == 'cat_shopping'
                    ? Icons.shopping_bag_outlined
                    : Icons.category_outlined,
                size: 42,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  category.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${money(controller, spent)} spent',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (limit != null) ...[
            const SizedBox(height: 6),
            Text('Limit · ${money(controller, limit)}'),
            const SizedBox(height: 12),
            if (!controller.hideAmounts)
              HisaabProgress(
                value: progress,
                color: color,
                label: '${category.name} spending progress',
              ),
            const SizedBox(height: 8),
            Text(
              over
                  ? '${money(controller, spent - limit)} over'
                  : '${money(controller, limit - spent)} left',
              style: TextStyle(color: over ? color : null),
            ),
          ] else
            const Text('No limit set'),
          if (onEdit != null)
            TextButton(
              onPressed: onEdit,
              child: Text(limit == null ? 'Set limit' : 'Edit limit'),
            ),
        ],
      ),
    );
  }
}

// The route owns the controller until its exit transition and text field unmount.
class _DialogTextDraft extends StatefulWidget {
  const _DialogTextDraft({required this.builder, this.initialText = ''});
  final String initialText;
  final Widget Function(BuildContext, TextEditingController) builder;
  @override
  State<_DialogTextDraft> createState() => _DialogTextDraftState();
}

class _DialogTextDraftState extends State<_DialogTextDraft> {
  late final _text = TextEditingController(text: widget.initialText);
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _text);
}
