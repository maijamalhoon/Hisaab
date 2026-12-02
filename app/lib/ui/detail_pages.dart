import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../domain/models.dart';
import 'design.dart';
import 'forms.dart';
import 'money_actions.dart';
import 'reminder_form.dart';
import 'sync_page.dart';

class _UnavailableRecord extends StatelessWidget {
  const _UnavailableRecord(this.controller, this.title);
  final FinanceController controller;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Record unavailable',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        const Text(
          'This record is no longer in the current data. Check Sync & review for changes that need attention.',
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SyncPage(controller: controller),
            ),
          ),
          child: const Text('Sync & review'),
        ),
      ],
    ),
  );
}

class PersonPage extends StatelessWidget {
  const PersonPage({
    super.key,
    required this.controller,
    required this.personId,
  });
  final FinanceController controller;
  final String personId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final person = controller.state.people[personId];
      if (person == null) return _UnavailableRecord(controller, 'Person');
      final summary = controller.state.personSummary(personId);
      final obligations = controller.state.obligations.values
          .where((o) => o.personId == personId && !o.isClosed)
          .toList();
      return Scaffold(
        appBar: AppBar(
          title: Text(person.name),
          actions: [
            IconButton(
              tooltip: 'Edit person',
              onPressed: () => editRecordForm(context, controller, person),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                PersonAvatar(person, size: 64),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Text(person.relationship),
                    ],
                  ),
                ),
              ],
            ),
            if (person.archived)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Archived. Restore this person to record new activity. Open debts and history stay.',
                ),
              ),
            const SizedBox(height: 26),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                Chip(
                  label: Text(
                    'Owes you ${money(controller, summary.owedToYouMinor)}',
                  ),
                  avatar: const Icon(Icons.south_west_rounded, size: 18),
                ),
                Chip(
                  label: Text(
                    'You owe ${money(controller, summary.youOweMinor)}',
                  ),
                  avatar: const Icon(Icons.north_east_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: person.archived
                      ? null
                      : () => entryForm(
                          context,
                          controller,
                          kind: MovementKind.lend,
                          personId: personId,
                        ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New loan'),
                ),
                TextButton(
                  onPressed: person.archived
                      ? null
                      : () => openingDebtForm(context, controller, personId),
                  child: const Text('Add existing debt'),
                ),
                if (summary.owedToYouMinor > BigInt.zero)
                  OutlinedButton(
                    onPressed: person.archived
                        ? null
                        : () => entryForm(
                            context,
                            controller,
                            kind: MovementKind.receive,
                            personId: personId,
                          ),
                    child: const Text('Receive payment'),
                  ),
                if (summary.youOweMinor > BigInt.zero)
                  OutlinedButton(
                    onPressed: person.archived
                        ? null
                        : () => entryForm(
                            context,
                            controller,
                            kind: MovementKind.repay,
                            personId: personId,
                          ),
                    child: const Text('Repay'),
                  ),
              ],
            ),
            SectionTitle(
              obligations.isEmpty ? 'All clear' : 'Open obligations',
            ),
            if (obligations.isEmpty)
              const Text('Your history stays right here.'),
            for (final ob in obligations)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ob.direction == ObligationDirection.receivable
                            ? 'Owes you'
                            : 'You owe',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        money(controller, ob.remainingMinor),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        ob.title.isEmpty
                            ? 'Loan · ${ob.createdDate}'
                            : ob.title,
                      ),
                      if (ob.dueDate != null) Text('Due ${ob.dueDate}'),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: person.archived
                            ? null
                            : () => ob.isBill
                                  ? billForm(context, controller, billId: ob.id)
                                  : entryForm(
                                      context,
                                      controller,
                                      kind:
                                          ob.direction ==
                                              ObligationDirection.receivable
                                          ? MovementKind.receive
                                          : MovementKind.repay,
                                      personId: personId,
                                      obligationId: ob.id,
                                    ),
                        child: const Text('Record payment'),
                      ),
                      TextButton(
                        onPressed: person.archived
                            ? null
                            : () => writeOffForm(context, controller, ob),
                        child: const Text('Write off'),
                      ),
                      if (!controller.isDemo)
                        TextButton.icon(
                          onPressed: () =>
                              reminderForm(context, controller, ob.id),
                          icon: const Icon(Icons.notifications_none_rounded),
                          label: const Text('Reminder'),
                        ),
                    ],
                  ),
                ),
              ),
            const SectionTitle('History'),
            for (final e in controller.state.entries.reversed.where(
              (e) => e.personId == personId,
            ))
              EntryRow(controller: controller, entry: e),
          ],
        ),
      );
    },
  );
}

class BillsPage extends StatelessWidget {
  const BillsPage({super.key, required this.controller});
  final FinanceController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final bills =
          controller.state.obligations.values.where((o) => o.isBill).toList()
            ..sort((a, b) {
              if (a.isClosed != b.isClosed) return a.isClosed ? 1 : -1;
              return (a.dueDate ?? '9999').compareTo(b.dueDate ?? '9999');
            });
      final outstanding = bills.fold(
        BigInt.zero,
        (total, bill) => total + bill.remainingMinor,
      );
      return Scaffold(
        appBar: AppBar(title: const Text('Bills')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Surface(
              color: HisaabColors.mango,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Still to pay',
                    style: TextStyle(color: HisaabColors.ink),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    money(controller, outstanding),
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: HisaabColors.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => billForm(context, controller),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a bill'),
            ),
            const SizedBox(height: 20),
            if (bills.isEmpty)
              const Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HisaabEmblem(Icons.event_note_rounded),
                    SizedBox(height: 16),
                    Text('Nothing waiting.'),
                    SizedBox(height: 8),
                    Text(
                      'Keep one-time unpaid bills here. Adding a bill does not move money.',
                    ),
                  ],
                ),
              ),
            for (final bill in bills)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        bill.isClosed
                            ? controller.state.entries.any(
                                    (e) =>
                                        e.obligationId == bill.id &&
                                        e.kind == LedgerEntryKind.forgiveness &&
                                        !e.isReversed,
                                  )
                                  ? 'Closed · includes write-off'
                                  : 'Paid'
                            : '${money(controller, bill.remainingMinor)} remaining',
                      ),
                      if (bill.dueDate != null) Text('Due ${bill.dueDate}'),
                      Text(
                        'Payment category · ${controller.state.categories[bill.defaultCategoryId]?.name ?? 'Uncategorized'}',
                      ),
                      if (!bill.isClosed)
                        TextButton(
                          onPressed: () =>
                              billForm(context, controller, billId: bill.id),
                          child: const Text('Record payment'),
                        ),
                      if (!bill.isClosed && !controller.isDemo)
                        TextButton.icon(
                          onPressed: () =>
                              reminderForm(context, controller, bill.id),
                          icon: const Icon(Icons.notifications_none_rounded),
                          label: const Text('Reminder'),
                        ),
                      if (!bill.isClosed)
                        TextButton(
                          onPressed: () =>
                              billCategoryForm(context, controller, bill),
                          child: const Text('Change future category'),
                        ),
                      if (!bill.isClosed)
                        TextButton(
                          onPressed: () =>
                              writeOffForm(context, controller, bill),
                          child: const Text('Write off'),
                        ),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('History'),
                        children: [
                          for (final e
                              in controller.state.entries.reversed.where(
                                (e) => e.obligationId == bill.id,
                              ))
                            EntryRow(controller: controller, entry: e),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class AccountPage extends StatelessWidget {
  const AccountPage({
    super.key,
    required this.controller,
    required this.accountId,
  });
  final FinanceController controller;
  final String accountId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final account = controller.state.accounts[accountId];
      if (account == null) return _UnavailableRecord(controller, 'Account');
      return Scaffold(
        appBar: AppBar(
          title: Text(account.name),
          actions: [
            IconButton(
              tooltip: 'Edit account',
              onPressed: () => editRecordForm(context, controller, account),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Surface(
              color: accountColor(account.kind),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    accountIcon(account.kind),
                    color: HisaabColors.ink,
                    size: 32,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    money(controller, account.balanceMinor),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: HisaabColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${kindLabel(account.kind)} · ${controller.state.currencyCode}',
                    style: const TextStyle(color: HisaabColors.ink),
                  ),
                  if (account.kind == AccountKind.invest) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Last valued · ${account.lastValuationDate ?? account.openingDate}',
                      style: const TextStyle(color: HisaabColors.ink),
                    ),
                  ],
                ],
              ),
            ),
            if (account.archived)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Archived. Restore this account to record new money. Its balance still counts.',
                ),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: account.archived
                  ? null
                  : () async {
                      final kind = await chooseMoneyAction(
                        context,
                        hapticsEnabled: controller.hapticsEnabled,
                      );
                      if (kind != null && context.mounted) {
                        await entryForm(
                          context,
                          controller,
                          accountId: accountId,
                          kind: kind,
                        );
                      }
                    },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Record money'),
            ),
            TextButton.icon(
              onPressed: account.archived
                  ? null
                  : () => accountAdjustmentForm(
                      context,
                      controller,
                      accountId,
                      valuation: account.kind == AccountKind.invest,
                    ),
              icon: Icon(
                account.kind == AccountKind.invest
                    ? Icons.trending_up_rounded
                    : Icons.tune_rounded,
              ),
              label: Text(
                account.kind == AccountKind.invest
                    ? 'Update value'
                    : 'Correct balance',
              ),
            ),
            const SectionTitle('History'),
            for (final e in controller.state.entries.reversed.where(
              (e) =>
                  e.accountId == accountId || e.counterAccountId == accountId,
            ))
              EntryRow(controller: controller, entry: e),
          ],
        ),
      );
    },
  );
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, required this.controller});
  final FinanceController controller;
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  bool _includeArchived = false;
  FinanceController get controller => widget.controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final entries = controller.state.entries.reversed
          .where(
            (e) =>
                e.kind != LedgerEntryKind.archiveChange &&
                (_includeArchived || !controller.state.isEntryArchived(e)),
          )
          .toList();
      return Scaffold(
        appBar: AppBar(title: const Text('Activity')),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include archived'),
              value: _includeArchived,
              onChanged: (v) => setState(() => _includeArchived = v),
            ),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    HisaabEmblem(Icons.receipt_long_outlined),
                    SizedBox(height: 16),
                    Text('Your story starts here.'),
                    SizedBox(height: 8),
                    Text(
                      'New entries will appear here. Archived entries are available above.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            for (final entry in entries)
              EntryRow(controller: controller, entry: entry),
          ],
        ),
      );
    },
  );
}

String entryLabel(LedgerEntryKind kind) => switch (kind) {
  LedgerEntryKind.openingAccount => 'Opening balance',
  LedgerEntryKind.lend => 'Lent',
  LedgerEntryKind.borrow => 'Borrowed',
  LedgerEntryKind.settlement => 'Payment recorded',
  LedgerEntryKind.income => 'Income',
  LedgerEntryKind.expense => 'Expense',
  LedgerEntryKind.transfer => 'Transfer',
  LedgerEntryKind.reversal => 'Reversed',
  LedgerEntryKind.openingObligation => 'Existing debt',
  LedgerEntryKind.billCreated => 'Bill added',
  LedgerEntryKind.billPayment => 'Bill payment',
  LedgerEntryKind.refund => 'Refund',
  LedgerEntryKind.forgiveness => 'Written off',
  LedgerEntryKind.investmentValuation => 'Value updated',
  LedgerEntryKind.balanceCorrection => 'Balance corrected',
  LedgerEntryKind.recoverableExpense => 'Shared cost',
  LedgerEntryKind.recategorization => 'Category updated',
  LedgerEntryKind.archiveChange => 'Archive updated',
};

class EntryRow extends StatelessWidget {
  const EntryRow({super.key, required this.controller, required this.entry});
  final FinanceController controller;
  final LedgerEntry entry;
  String get _label {
    if (entry.kind == LedgerEntryKind.settlement &&
        entry.allocations.isNotEmpty) {
      final direction = controller
          .state
          .obligations[entry.allocations.first.obligationId]
          ?.direction;
      if (direction != null) {
        return direction == ObligationDirection.receivable
            ? 'Payment received'
            : 'Payment sent';
      }
    }
    return entryLabel(entry.kind);
  }

  @override
  Widget build(BuildContext context) {
    final thisContext = context;
    final person = controller.state.people[entry.personId];
    final account = controller.state.accounts[entry.accountId];
    final compact =
        MediaQuery.sizeOf(context).width < 390 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      leading: person != null
          ? PersonAvatar(person, size: 43)
          : Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: switch (entry.kind) {
                  LedgerEntryKind.income ||
                  LedgerEntryKind.refund => HisaabColors.mint,
                  LedgerEntryKind.expense ||
                  LedgerEntryKind.billPayment => HisaabColors.mango,
                  _ => Theme.of(context).colorScheme.primaryContainer,
                },
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                switch (entry.kind) {
                  LedgerEntryKind.income ||
                  LedgerEntryKind.refund => Icons.south_west_rounded,
                  LedgerEntryKind.expense ||
                  LedgerEntryKind.billPayment => Icons.north_east_rounded,
                  LedgerEntryKind.transfer => Icons.swap_horiz_rounded,
                  LedgerEntryKind.openingAccount =>
                    Icons.account_balance_wallet_outlined,
                  LedgerEntryKind.billCreated => Icons.event_note_rounded,
                  LedgerEntryKind.reversal => Icons.undo_rounded,
                  LedgerEntryKind.investmentValuation =>
                    Icons.trending_up_rounded,
                  LedgerEntryKind.balanceCorrection => Icons.tune_rounded,
                  _ => Icons.receipt_long_outlined,
                },
                size: 21,
                color:
                    entry.kind == LedgerEntryKind.income ||
                        entry.kind == LedgerEntryKind.refund ||
                        entry.kind == LedgerEntryKind.expense ||
                        entry.kind == LedgerEntryKind.billPayment
                    ? HisaabColors.ink
                    : Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
      title: Text(
        person?.name ?? (entry.note.isEmpty ? _label : entry.note),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '$_label${entry.isReversed ? ' · Reversed' : ''}\n${friendlyDate(context, entry.effectiveDate)}'
        ' / ${switch (entry.syncStatus) {
          SyncItemStatus.needsReview => 'Conflict',
          SyncItemStatus.accepted => 'Synced',
          SyncItemStatus.failed => 'Retry needed',
          _ => controller.sync == null ? 'Local' : 'Pending',
        }}'
        '${compact ? '\n${money(controller, entry.amountMinor)}' : ''}',
      ),
      trailing: compact
          ? null
          : Text(
              money(controller, entry.amountMinor),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => ListenableBuilder(
          listenable: controller,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_label, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(
                  money(controller, entry.amountMinor),
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 18),
                if (person != null) Text(person.name),
                if (account != null) Text(account.name),
                Text(entry.effectiveDate),
                if (entry.note.isNotEmpty) Text(entry.note),
                const SizedBox(height: 12),
                Text(
                  controller.sync == null
                      ? 'Local - saved on this device'
                      : switch (entry.syncStatus) {
                          SyncItemStatus.localCommitted ||
                          SyncItemStatus.uploading =>
                            'Pending - saved on this device',
                          SyncItemStatus.accepted => 'Synced - accepted online',
                          SyncItemStatus.needsReview =>
                            'Conflict - needs your review',
                          SyncItemStatus.failed =>
                            'Upload failed - device record kept',
                        },
                ),
                if (entry.kind != LedgerEntryKind.archiveChange)
                  TextButton.icon(
                    icon: const Icon(Icons.archive_outlined),
                    label: Text(
                      controller.state.isEntryArchived(entry)
                          ? 'Restore to activity'
                          : 'Archive from activity',
                    ),
                    onPressed: () async {
                      try {
                        await controller.archiveEntry(
                          entry.id,
                          !controller.state.isEntryArchived(entry),
                        );
                        if (context.mounted) Navigator.pop(context);
                      } catch (e) {
                        if (context.mounted) showFailure(context, e);
                      }
                    },
                  ),
                if (entry.categoryId != null)
                  Text(
                    'Category: ${controller.state.categories[controller.state.effectiveCategoryOf(entry)]?.name ?? 'Uncategorized'}',
                  ),
                if (entry.kind == LedgerEntryKind.recategorization &&
                    entry.reversedEntryId != null)
                  const Text(
                    'Category correction. Original entry kept in history.',
                  ),
                if (!entry.isReversed &&
                    {
                      LedgerEntryKind.expense,
                      LedgerEntryKind.recoverableExpense,
                      LedgerEntryKind.billPayment,
                      LedgerEntryKind.refund,
                    }.contains(entry.kind))
                  TextButton.icon(
                    onPressed: () =>
                        recategorizeForm(context, controller, entry),
                    icon: const Icon(Icons.category_outlined),
                    label: const Text('Correct category'),
                  ),
                if (!entry.isReversed &&
                    {
                      LedgerEntryKind.expense,
                      LedgerEntryKind.income,
                      LedgerEntryKind.transfer,
                      LedgerEntryKind.refund,
                      LedgerEntryKind.recoverableExpense,
                      LedgerEntryKind.lend,
                      LedgerEntryKind.borrow,
                      LedgerEntryKind.settlement,
                    }.contains(entry.kind))
                  TextButton.icon(
                    onPressed: () {
                      try {
                        controller.state.reverseEntry(
                          opId: 'preview',
                          entryId: entry.id,
                          effectiveDate: FinanceController.today(),
                        );
                      } catch (e) {
                        showFailure(context, e);
                        return;
                      }
                      final kind = switch (entry.kind) {
                        LedgerEntryKind.income => MovementKind.income,
                        LedgerEntryKind.transfer => MovementKind.transfer,
                        LedgerEntryKind.refund => MovementKind.refund,
                        LedgerEntryKind.recoverableExpense =>
                          MovementKind.recoverable,
                        LedgerEntryKind.lend => MovementKind.lend,
                        LedgerEntryKind.borrow => MovementKind.borrow,
                        LedgerEntryKind.settlement =>
                          controller
                                      .state
                                      .obligations[entry
                                          .allocations
                                          .first
                                          .obligationId]
                                      ?.direction ==
                                  ObligationDirection.receivable
                              ? MovementKind.receive
                              : MovementKind.repay,
                        _ => MovementKind.expense,
                      };
                      Navigator.pop(context);
                      entryForm(
                        thisContext,
                        controller,
                        kind: kind,
                        correction: entry,
                      );
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Correct entry'),
                  ),
                if (!entry.isReversed &&
                    entry.kind == LedgerEntryKind.billPayment)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      billForm(
                        thisContext,
                        controller,
                        billId: entry.obligationId,
                        correction: entry,
                      );
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Correct bill payment'),
                  ),
                if (entry.allocations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final a in entry.allocations)
                    Text(
                      'Applied to loan: ${money(controller, a.amountMinor)}',
                    ),
                ],
                if (!entry.isReversed &&
                    entry.kind != LedgerEntryKind.reversal &&
                    entry.kind != LedgerEntryKind.openingAccount &&
                    entry.kind != LedgerEntryKind.openingObligation &&
                    entry.kind != LedgerEntryKind.investmentValuation &&
                    entry.kind != LedgerEntryKind.recategorization &&
                    entry.kind != LedgerEntryKind.archiveChange)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.undo_rounded),
                      label: const Text('Reverse entry'),
                      onPressed: () async {
                        final yes = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Reverse this entry?'),
                            content: const Text(
                              'Linked balances will be restored. The history stays visible.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Keep entry'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Reverse'),
                              ),
                            ],
                          ),
                        );
                        if (yes != true || !context.mounted) return;
                        try {
                          await controller.reverse(
                            entry.id,
                            'Correcting an entry',
                          );
                          if (context.mounted) Navigator.pop(context);
                        } catch (e) {
                          if (context.mounted) showFailure(context, e);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
