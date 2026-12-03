import 'account_data_page.dart';
import 'sync_page.dart';
import 'device_lock_gate.dart';
import 'manage_records_page.dart';

import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../domain/models.dart';
import '../domain/money.dart';
import 'design.dart';
import 'forms.dart';
import 'detail_pages.dart';
import 'money_actions.dart';
import 'budgets_page.dart';
import 'monthly_spending_card.dart';
import 'backup_page.dart';
import '../notifications/payment_reminders.dart';

class HisaabShell extends StatefulWidget {
  const HisaabShell({
    super.key,
    required this.controller,
    this.onExitDemo,
    this.onSignOut,
    this.onExitDevice,
    this.onDeviceMigration,
  });
  final FinanceController controller;
  final VoidCallback? onExitDemo;
  final Future<void> Function()? onSignOut;
  final VoidCallback? onExitDevice;
  final Future<void> Function()? onDeviceMigration;
  @override
  State<HisaabShell> createState() => _HisaabShellState();
}

class _HisaabShellState extends State<HisaabShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeviceReminderDelivery.tapped.addListener(_reminderTap);
    c.deviceLock?.addListener(_reminderTap);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reminderTap();
    });
  }

  void _reminderTap() {
    final tap = DeviceReminderDelivery.tapped.value;
    if (tap == null ||
        c.isDemo ||
        c.deviceLock?.locked == true ||
        tap.vault != c.activeVaultId ||
        !mounted) {
      return;
    }
    if (tap.obligation == '__budget__') {
      DeviceReminderDelivery.tapped.value = null;
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => BudgetsPage(controller: c)),
      );
      return;
    }
    if (tap.action == 'snooze_hour') {
      DeviceReminderDelivery.tapped.value = null;
      c.snoozeReminder(tap.obligation).catchError((Object e) {
        if (mounted) showFailure(context, e);
      });
      return;
    }
    final ob = c.state.obligations[tap.obligation];
    DeviceReminderDelivery.tapped.value = null;
    if (ob == null) return;
    if (ob.isBill) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => BillsPage(controller: c)),
      );
    } else if (c.state.people[ob.personId] != null) {
      _person(c.state.people[ob.personId]!);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      c.sync?.resume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      c.sync?.pause();
    }
  }

  int _tab = 0;
  String _search = '';
  int _peopleFilter = 0;
  int? _holding;
  final _scroll = ScrollController();
  final _searchField = TextEditingController();
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DeviceReminderDelivery.tapped.removeListener(_reminderTap);
    c.deviceLock?.removeListener(_reminderTap);
    _scroll.dispose();
    _searchField.dispose();
    super.dispose();
  }

  final _tabOffsets = <int, double>{};
  void _selectTab(int index) {
    if (index == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (_scroll.hasClients) _tabOffsets[_tab] = _scroll.offset;
    setState(() => _tab = index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tab == index && _scroll.hasClients) {
        _scroll.jumpTo(
          (_tabOffsets[index] ?? 0).clamp(0, _scroll.position.maxScrollExtent),
        );
      }
    });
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
    if (c.recoverySealed) return;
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
          ListTile(
            leading: const Icon(Icons.person_outline_rounded),
            title: const Text('Your profile'),
            onTap: () => profileForm(context, c),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note_rounded),
            title: const Text('Manage records'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                MaterialPageRoute<void>(
                  builder: (_) => ManageRecordsPage(controller: c),
                ),
              );
            },
          ),
          if (c.deviceLock != null)
            ListTile(
              leading: const Icon(Icons.lock_outline_rounded),
              title: const Text('App lock'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  this.context,
                  MaterialPageRoute<void>(
                    builder: (_) => DeviceLockSettings(lock: c.deviceLock!),
                  ),
                );
              },
            ),
          const SizedBox(height: 20),
          if (!c.isDemo)
            ListenableBuilder(
              listenable: c,
              builder: (context, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Budget alerts'),
                value: c.budgetAlertsEnabled,
                onChanged: (v) async {
                  try {
                    await c.setBudgetAlerts(v);
                  } catch (e) {
                    if (context.mounted) showFailure(context, e);
                  }
                },
              ),
            ),
          if (!c.isDemo)
            ListenableBuilder(
              listenable: c,
              builder: (context, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reminder sound'),
                value: c.soundsEnabled,
                onChanged: (value) async {
                  try {
                    await c.setNotificationSound(value);
                  } catch (e) {
                    if (context.mounted) showFailure(context, e);
                  }
                },
              ),
            ),
          ListenableBuilder(
            listenable: c,
            builder: (context, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Touch feedback'),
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
          if (c.sync != null)
            ListenableBuilder(
              listenable: c.sync!,
              builder: (context, _) => ListTile(
                leading: Icon(
                  c.sync!.error != null
                      ? Icons.cloud_off_rounded
                      : Icons.cloud_sync_rounded,
                ),
                title: Text(
                  c.sync!.busy
                      ? 'Syncing...'
                      : '${c.sync!.pendingCount} pending / ${c.sync!.reviewCount} to review',
                ),
                subtitle: c.sync!.error == null ? null : const Text('Offline'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    this.context,
                    MaterialPageRoute<void>(
                      builder: (_) => SyncPage(controller: c),
                    ),
                  );
                },
              ),
            ),
          if (c.sync == null)
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.phone_android_rounded),
              title: Text('On this device'),
            ),
          if (!c.isDemo)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.backup_rounded),
              title: const Text('Backup & export'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(this.context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BackupPage(controller: c),
                  ),
                );
              },
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.currency_exchange_rounded),
            title: Text('Currency · ${c.state.currencyCode}'),
          ),
          ListenableBuilder(
            listenable: c,
            builder: (context, _) => DropdownButtonFormField<String>(
              key: ValueKey('appearance-${c.themePreference}'),
              initialValue: c.themePreference,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Appearance',
                prefixIcon: Icon(Icons.palette_outlined),
              ),
              items: const [
                DropdownMenuItem(value: 'system', child: Text('Device theme')),
                DropdownMenuItem(value: 'light', child: Text('Light')),
                DropdownMenuItem(value: 'dark', child: Text('Dark')),
              ],
              onChanged: (value) async {
                if (value == null) return;
                try {
                  await c.setTheme(value);
                } catch (error) {
                  if (context.mounted) showFailure(context, error);
                }
              },
            ),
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
          if (widget.onDeviceMigration != null)
            ListTile(
              leading: const Icon(Icons.phone_android_rounded),
              title: const Text('Device records'),
              onTap: () {
                Navigator.pop(context);
                widget.onDeviceMigration!();
              },
            ),
          if (widget.onSignOut != null)
            ListTile(
              leading: const Icon(Icons.manage_accounts_outlined),
              title: const Text('Account & data'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  this.context,
                  MaterialPageRoute<void>(
                    builder: (_) => AccountDataPage(
                      controller: c,
                      signOut: widget.onSignOut,
                    ),
                  ),
                );
              },
            ),
          if (widget.onSignOut != null)
            TextButton.icon(
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Sign out?'),
                    content: VisualFact(
                      icon: Icons.cloud_upload_outlined,
                      label: '${c.sync?.pendingCount ?? 0} pending',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Stay'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                );
                if (yes != true || !context.mounted) return;
                Navigator.pop(context);
                await widget.onSignOut!();
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          if (widget.onExitDevice != null)
            TextButton(
              onPressed: widget.onExitDevice,
              child: const Text('Back to sign-in'),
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
              constraints: const BoxConstraints(
                maxWidth: HisaabLayout.readingWidth,
              ),
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (c.deviceMigrationOwner != null)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: VisualFact(
                                icon: Icons.lock_outline_rounded,
                                label: 'Original copy · Read-only',
                                value:
                                    'Use the signed-in account for new records',
                              ),
                            ),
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
                              if (c.sync != null)
                                ListenableBuilder(
                                  listenable: c.sync!,
                                  builder: (context, _) => IconButton(
                                    tooltip:
                                        '${c.sync!.pendingCount} pending, ${c.sync!.reviewCount} conflicts',
                                    icon: Icon(
                                      c.sync!.reviewCount > 0
                                          ? Icons.cloud_off_rounded
                                          : Icons.cloud_sync_rounded,
                                    ),
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => SyncPage(controller: c),
                                      ),
                                    ),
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
                                        ? 'Demo'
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
          minimum: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Center(
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(
                maxWidth: HisaabLayout.readingWidth,
              ),
              padding: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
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
                                ? Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer
                                : Colors.transparent,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onSurface,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedScale(
                                scale: _tab == i ? 1.12 : 1,
                                duration: HisaabMotion.duration(context, 200),
                                curve: Curves.easeOutCubic,
                                child: Icon(
                                  [
                                    Icons.home_outlined,
                                    Icons.people_outline_rounded,
                                    Icons.wallet_outlined,
                                  ][i],
                                  size: 23,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ['Home', 'People', 'Money'][i],
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Add a record',
                    onPressed: c.recoverySealed ? null : _add,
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
      if (c.reminderWarning != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Reminder needs attention',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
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
          title: 'No accounts',
          action: 'Add an account',
          onAction: () => accountForm(context, c),
        ),
      ],
      if (open.isNotEmpty) ...[
        const SectionTitle('On your radar'),
        for (final ob in open.take(3)) _obligationRow(ob),
      ],
      SectionTitle(
        'Monthly spending',
        action: 'Budgets',
        onAction: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => BudgetsPage(controller: c)),
        ),
      ),
      MonthlySpendingCard(
        controller: c,
        month: FinanceController.today().substring(0, 7),
      ),
      if (c.state.budgetRules.isNotEmpty) ...[
        const SizedBox(height: 16),
        BudgetOverview(controller: c),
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
      onTap: ob.isBill
          ? () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => BillsPage(controller: c)),
            )
          : person == null
          ? null
          : () => _person(person),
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
                        '${MoneyCodec.ratioBasisPoints(values[selected], total) / 100}%',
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
            VisualFact(
              icon: Icons.remove_circle_outline_rounded,
              label: 'Negative balances',
              value: money(
                c,
                c.state.accounts.values
                    .where((a) => a.balanceMinor < BigInt.zero)
                    .fold(BigInt.zero, (sum, a) => sum + a.balanceMinor),
              ),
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
    final noPeople = c.state.people.isEmpty;
    final archivedOnly =
        !noPeople && c.state.people.values.every((p) => p.archived);
    return [
      if (!noPeople) ...[
        TextField(
          controller: _searchField,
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
      ],
      SectionTitle(
        'Your people',
        action: noPeople ? null : 'Add person',
        onAction: () => personForm(context, c),
      ),
      if (people.isEmpty)
        EmptyState(
          icon: Icons.people_outline_rounded,
          title: noPeople
              ? 'No people'
              : archivedOnly
              ? 'Your people are archived'
              : 'No matches',
          action: noPeople
              ? 'Add person'
              : archivedOnly
              ? 'Manage records'
              : 'Clear filters',
          onAction: () {
            if (noPeople) {
              personForm(context, c);
              return;
            }
            if (archivedOnly) {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ManageRecordsPage(controller: c),
                ),
              );
              return;
            }
            setState(() {
              _searchField.clear();
              _search = '';
              _peopleFilter = 0;
            });
          },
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
              subtitle: p.relationship.isEmpty && !_compact
                  ? null
                  : Text(
                      [
                        if (p.relationship.isNotEmpty) p.relationship,
                        if (_compact) _personAmounts(p),
                      ].join('\n'),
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
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.receipt_long_outlined),
        title: const Text('Bills'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => BillsPage(controller: c)),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.donut_large_rounded),
        title: const Text('Budgets'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => BudgetsPage(controller: c)),
        ),
      ),
      if (accounts.isEmpty)
        EmptyState(
          icon: Icons.wallet_outlined,
          title: 'No accounts',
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
