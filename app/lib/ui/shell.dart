import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../domain/models.dart';
import '../domain/money.dart';
import 'design.dart';
import 'forms.dart';
import 'detail_pages.dart';
import 'money_actions.dart';

class HisaabShell extends StatefulWidget {
  const HisaabShell({super.key, required this.controller, this.onExitDemo});
  final FinanceController controller;
  final VoidCallback? onExitDemo;
  @override
  State<HisaabShell> createState() => _HisaabShellState();
}

class _HisaabShellState extends State<HisaabShell> {
  int _tab = 0;
  String _search = '';
  int _peopleFilter = 0;
  int? _holding;
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() => _tab = index);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  FinanceController get c => widget.controller;
  bool get _compact =>
      MediaQuery.sizeOf(context).width < 390 ||
      MediaQuery.textScalerOf(context).scale(14) > 20;
  void _person(Person person) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PersonPage(controller: c, personId: person.id),
    ),
  );
  void _account(Account account) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AccountPage(controller: c, accountId: account.id),
    ),
  );
  Future<void> _add() async {
    SetupAction? setup;
    final kind = await chooseMoneyAction(
      context,
      hapticsEnabled: c.hapticsEnabled,
      onSetupSelected: (value) => setup = value,
    );
    if (!mounted) return;
    if (setup == SetupAction.account) {
      await accountForm(context, c);
      return;
    }
    if (setup == SetupAction.person) {
      await personForm(context, c);
      return;
    }
    if (kind == null) return;
    if (c.state.accounts.values.every((a) => a.archived)) {
      await accountForm(context, c);
      if (!mounted || c.state.accounts.values.every((a) => a.archived)) {
        return;
      }
    }
    await entryForm(context, c, kind: kind);
  }

  Future<void> _settings() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your space', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          ListenableBuilder(
            listenable: c,
            builder: (context, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Touch feedback'),
              subtitle: const Text('Gentle taps for actions and saves'),
              value: c.hapticsEnabled,
              onChanged: (value) async {
                try {
                  await c.setHaptics(value);
                } catch (error) {
                  if (context.mounted) showFailure(context, error);
                }
              },
            ),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.phone_android_rounded),
            title: Text('On this device'),
            subtitle: Text(
              'This early alpha saves locally. Cloud sign-in, sync and backup are not connected yet.',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.currency_exchange_rounded),
            title: Text('Currency · ${c.state.currencyCode}'),
            subtitle: const Text('One currency for your records.'),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.palette_outlined),
            title: Text('Appearance'),
            subtitle: Text('Follows your device theme'),
          ),
          if (c.isDemo)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                widget.onExitDemo?.call();
              },
              child: const Text('Leave demo'),
            ),
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Hisaab Alpha',
            ),
            child: const Text('Licences'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (c.isDemo)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                children: [
                                  const Text(
                                    'DEMO · FICTIONAL RECORDS',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: widget.onExitDemo,
                                    child: const Text('Leave demo'),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              if (_tab == 0) ...[
                                const BrandMark(size: 34),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Text(
                                  ['Hisaab', 'People', 'Money'][_tab],
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                ),
                              ),
                              IconButton(
                                tooltip: c.hideAmounts
                                    ? 'Show amounts'
                                    : 'Hide amounts',
                                onPressed: () async {
                                  try {
                                    await c.togglePrivacy();
                                  } catch (e) {
                                    if (context.mounted) {
                                      showFailure(context, e);
                                    }
                                  }
                                },
                                icon: Icon(
                                  c.hideAmounts
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Your space',
                                onPressed: _settings,
                                icon: const Icon(Icons.tune_rounded),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 24),
                            child: Row(
                              children: [
                                Icon(
                                  c.saving
                                      ? Icons.more_horiz
                                      : Icons.check_circle_outline_rounded,
                                  size: 15,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    c.saving
                                        ? 'Saving…'
                                        : c.isDemo
                                        ? 'Changes stay in this demo'
                                        : 'On this device',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            child: Column(
                              key: ValueKey(_tab),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: switch (_tab) {
                                0 => _home(),
                                1 => _people(),
                                _ => _money(),
                              },
                            ),
                          ),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Center(
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: Semantics(
                        selected: _tab == i,
                        child: TextButton(
                          onPressed: () => _selectTab(i),
                          style: TextButton.styleFrom(
                            backgroundColor: _tab == i
                                ? Theme.of(context).colorScheme.surface
                                : Colors.transparent,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onSurface,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                [
                                  Icons.home_outlined,
                                  Icons.people_outline_rounded,
                                  Icons.wallet_outlined,
                                ][i],
                                size: 23,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ['Home', 'People', 'Money'][i],
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Add a record',
                    onPressed: _add,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(54, 54),
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _home() {
    final totals = c.state.computeHomeTotals();
    final open = c.state.obligations.values.where((o) => !o.isClosed).toList()
      ..sort((a, b) => (a.dueDate ?? '9999').compareTo(b.dueDate ?? '9999'));
    return [
      Surface(
        color: const Color(0xFFDDD5FB),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(
                  child: Text(
                    'Bank & cash',
                    style: TextStyle(
                      color: HisaabColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(Icons.north_east_rounded, color: HisaabColors.ink),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              money(c, totals.bankAndCashMinor),
              style: const TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.7,
                color: HisaabColors.ink,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Icon(
                  Icons.blur_circular_rounded,
                  color: HisaabColors.ink,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Net worth  ${money(c, totals.netWorthMinor)}',
                    style: const TextStyle(
                      color: HisaabColors.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _balanceTile(
              'You are owed',
              totals.owedToYouMinor,
              HisaabColors.mint,
              Icons.south_west_rounded,
              () => setState(() {
                _tab = 1;
                _peopleFilter = 1;
              }),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _balanceTile(
              'You owe',
              totals.youOweMinor,
              HisaabColors.pink,
              Icons.north_east_rounded,
              () => setState(() {
                _tab = 1;
                _peopleFilter = 2;
              }),
            ),
          ),
        ],
      ),
      if (c.state.accounts.isEmpty) ...[
        const SizedBox(height: 24),
        EmptyState(
          icon: Icons.wallet_outlined,
          title: 'A clear picture starts here.',
          body: 'Add where you keep your money.',
          action: 'Add an account',
          onAction: () => accountForm(context, c),
        ),
      ],
      if (open.isNotEmpty) ...[
        const SectionTitle('On your radar'),
        for (final ob in open.take(3)) _obligationRow(ob),
      ],
      if (c.state.accounts.values.any((a) => a.balanceMinor > BigInt.zero)) ...[
        const SectionTitle('Where your money is'),
        _holdings(),
      ],
      if (c.state.entries.isNotEmpty) ...[
        SectionTitle(
          'Recent activity',
          action: 'See all',
          onAction: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ActivityPage(controller: c),
            ),
          ),
        ),
        Surface(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              for (final e in c.state.entries.reversed.take(4))
                EntryRow(controller: c, entry: e),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _balanceTile(
    String label,
    BigInt amount,
    Color color,
    IconData icon,
    VoidCallback onTap,
  ) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(26),
      child: Surface(
        color: color,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: HisaabColors.ink, size: 22),
            const SizedBox(height: 14),
            Text(
              label,
              style: const TextStyle(color: HisaabColors.ink, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Text(
              money(c, amount),
              style: const TextStyle(
                color: HisaabColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 21,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _obligationRow(Obligation ob) {
    final person = c.state.people[ob.personId];
    final overdue =
        ob.dueDate != null &&
        ob.dueDate!.compareTo(FinanceController.today()) < 0;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: person != null
          ? PersonAvatar(person)
          : const Icon(Icons.receipt_long_outlined),
      title: Text(person?.name ?? ob.title),
      subtitle: Text(
        '${ob.direction == ObligationDirection.receivable ? 'Owes you' : 'You owe'}'
        '${ob.dueDate == null ? '' : ' · ${overdue ? 'Overdue' : 'Due'} ${ob.dueDate}'}'
        '${_compact ? '\n${money(c, ob.remainingMinor)}' : ''}',
      ),
      trailing: _compact
          ? null
          : Text(
              money(c, ob.remainingMinor),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
      onTap: person == null ? null : () => _person(person),
    );
  }

  Widget _holdings() {
    final kinds = AccountKind.values
        .where(
          (k) => c.state.accounts.values.any(
            (a) => a.kind == k && a.balanceMinor > BigInt.zero,
          ),
        )
        .toList();
    final values = [
      for (final k in kinds)
        c.state.accounts.values
            .where((a) => a.kind == k && a.balanceMinor > BigInt.zero)
            .fold(BigInt.zero, (sum, a) => sum + a.balanceMinor),
    ];
    final total = values.fold(BigInt.zero, (sum, a) => sum + a);
    final selected = _holding != null && _holding! < kinds.length
        ? _holding
        : null;
    return Surface(
      child: Column(
        children: [
          Row(
            children: [
              if (!c.hideAmounts && !_compact) ...[
                InkWell(
                  onTap: () => setState(
                    () => _holding = ((selected ?? -1) + 1) % kinds.length,
                  ),
                  borderRadius: BorderRadius.circular(70),
                  child: HoldingsRing(
                    values: values,
                    colors: kinds.map(accountColor).toList(),
                    label: 'Positive account holdings. Tap to select the next account type.',
                  ),
                ),
                const SizedBox(width: 18),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected == null
                          ? 'Positive holdings'
                          : kindLabel(kinds[selected]),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      money(c, selected == null ? total : values[selected]),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (selected != null && !c.hideAmounts)
                      Text(
                        '${MoneyCodec.ratioBasisPoints(values[selected], total) / 100}% of positive holdings',
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < kinds.length; i++)
            Semantics(
              selected: selected == i,
              child: ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: accountColor(kinds[i]),
                    shape: BoxShape.circle,
                  ),
                ),
                title: Text(kindLabel(kinds[i])),
                subtitle: _compact ? Text(money(c, values[i])) : null,
                trailing: _compact ? null : Text(money(c, values[i])),
                onTap: () =>
                    setState(() => _holding = selected == i ? null : i),
              ),
            ),
          if (c.state.accounts.values.any((a) => a.balanceMinor < BigInt.zero))
            const Text(
              'Negative balances are included in net worth, outside this chart.',
            ),
        ],
      ),
    );
  }

  List<Widget> _people() {
    final people = c.state.people.values.where((p) {
      if (p.archived || !p.name.toLowerCase().contains(_search.toLowerCase())) {
        return false;
      }
      final s = c.state.personSummary(p.id);
      return switch (_peopleFilter) {
        1 => s.owedToYouMinor > BigInt.zero,
        2 => s.youOweMinor > BigInt.zero,
        3 => s.allSettled,
        _ => true,
      };
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
    return [
      TextField(
        decoration: const InputDecoration(
          hintText: 'Find someone',
          prefixIcon: Icon(Icons.search_rounded),
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (var i = 0; i < 4; i++)
            ChoiceChip(
              label: Text(['All', 'Owed to me', 'I owe', 'Settled'][i]),
              selected: _peopleFilter == i,
              onSelected: (_) => setState(() => _peopleFilter = i),
            ),
        ],
      ),
      SectionTitle(
        'Your people',
        action: 'Add person',
        onAction: () => personForm(context, c),
      ),
      if (people.isEmpty)
        EmptyState(
          icon: Icons.people_outline_rounded,
          title: c.state.people.isEmpty
              ? 'Money has a human side.'
              : 'No matches here.',
          body: c.state.people.isEmpty
              ? 'Keep a clear record with someone you know.'
              : 'Try another name or filter.',
          action: 'Add person',
          onAction: () => personForm(context, c),
        ),
      for (final p in people)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Surface(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: PersonAvatar(p),
              title: Text(
                p.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${p.relationship.isEmpty ? 'Personal record' : p.relationship}'
                '${_compact ? '\n${_personAmounts(p)}' : ''}',
              ),
              trailing: _compact
                  ? null
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (c.state.personSummary(p.id).owedToYouMinor >
                            BigInt.zero)
                          Text(
                            'Owes you ${money(c, c.state.personSummary(p.id).owedToYouMinor)}',
                          ),
                        if (c.state.personSummary(p.id).youOweMinor >
                            BigInt.zero)
                          Text(
                            'You owe ${money(c, c.state.personSummary(p.id).youOweMinor)}',
                          ),
                        if (c.state.personSummary(p.id).allSettled)
                          const Text('All clear'),
                      ],
                    ),
              onTap: () => _person(p),
            ),
          ),
        ),
    ];
  }

  String _personAmounts(Person person) {
    final summary = c.state.personSummary(person.id);
    return [
      if (summary.owedToYouMinor > BigInt.zero)
        'Owes you ${money(c, summary.owedToYouMinor)}',
      if (summary.youOweMinor > BigInt.zero)
        'You owe ${money(c, summary.youOweMinor)}',
      if (summary.allSettled) 'All clear',
    ].join('\n');
  }

  List<Widget> _money() {
    final accounts = c.state.accounts.values.where((a) => !a.archived).toList();
    final total = c.state.accounts.values.fold(
      BigInt.zero,
      (sum, a) => sum + a.balanceMinor,
    );
    return [
      Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Across your accounts'),
            const SizedBox(height: 12),
            Text(
              money(c, total),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 10),
            Text(
              '${accounts.length} accounts · ${c.state.currencyCode}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      SectionTitle(
        'Your accounts',
        action: 'Add account',
        onAction: () => accountForm(context, c),
      ),
      if (accounts.isEmpty)
        EmptyState(
          icon: Icons.wallet_outlined,
          title: 'Give your money a home.',
          body: 'Your bank, wallet and savings, together.',
          action: 'Add account',
          onAction: () => accountForm(context, c),
        ),
      for (final a in accounts)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _account(a),
              borderRadius: BorderRadius.circular(28),
              child: Surface(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: accountColor(a.kind),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(accountIcon(a.kind), color: HisaabColors.ink),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            kindLabel(a.kind),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            money(c, a.balanceMinor),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        ),
    ];
  }
}
