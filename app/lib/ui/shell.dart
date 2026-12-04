import 'account_data_page.dart';
import 'sync_page.dart';
import 'device_lock_gate.dart';
import 'manage_records_page.dart';

import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../domain/models.dart';
import '../domain/money.dart';
import 'design.dart';
import 'visuals.dart';
import 'avatar_catalog.dart';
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
  bool get _largeNavigation => MediaQuery.textScalerOf(context).scale(14) > 20;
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

  Future<void> _settings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ListenableBuilder(
          listenable: c,
          builder: (context, _) => Scaffold(
            appBar: AppBar(title: const Text('Your space')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: HisaabLayout.formWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Surface(
                        child: Row(
                          children: [
                            AvatarPortrait(
                              seed: c.profileAvatarSeed,
                              colorHex: c.profileColor,
                              photo: c.profilePhoto,
                              size: 64,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.profileName.isEmpty
                                        ? 'Your Hisaab'
                                        : c.profileName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    c.state.currencyCode,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SectionTitle('Profile & security'),
                      Surface(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.person_outline_rounded),
                              title: const Text('Your profile'),
                              onTap: () => profileForm(context, c),
                            ),
                            if (c.deviceLock != null)
                              ListTile(
                                leading: const Icon(Icons.lock_outline_rounded),
                                title: const Text('App lock'),
                                onTap: () {
                                  Navigator.push(
                                    this.context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => DeviceLockSettings(
                                        lock: c.deviceLock!,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            if (widget.onSignOut != null)
                              ListTile(
                                leading: const Icon(
                                  Icons.manage_accounts_outlined,
                                ),
                                title: const Text('Account & data'),
                                onTap: () {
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
                          ],
                        ),
                      ),
                      const SectionTitle('Your records'),
                      Surface(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.edit_note_rounded),
                              title: const Text('Manage records'),
                              onTap: () {
                                Navigator.push(
                                  this.context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        ManageRecordsPage(controller: c),
                                  ),
                                );
                              },
                            ),
                            if (!c.isDemo)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.backup_rounded),
                                title: const Text('Backup & export'),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () {
                                  Navigator.of(this.context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => BackupPage(controller: c),
                                    ),
                                  );
                                },
                              ),
                            if (widget.onDeviceMigration != null)
                              ListTile(
                                leading: const Icon(
                                  Icons.phone_android_rounded,
                                ),
                                title: const Text('Device records'),
                                onTap: () {
                                  Navigator.pop(context);
                                  widget.onDeviceMigration!();
                                },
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
                                  subtitle: c.sync!.error == null
                                      ? null
                                      : const Text('Offline'),
                                  onTap: () {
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
                          ],
                        ),
                      ),
                      const SectionTitle('Make it yours'),
                      Surface(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            ListenableBuilder(
                              listenable: c,
                              builder: (context, _) =>
                                  DropdownButtonFormField<String>(
                                    key: ValueKey(
                                      'appearance-${c.themePreference}',
                                    ),
                                    initialValue: c.themePreference,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Appearance',
                                      prefixIcon: Icon(Icons.palette_outlined),
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'system',
                                        child: Text('Device theme'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'light',
                                        child: Text('Light'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'dark',
                                        child: Text('Dark'),
                                      ),
                                    ],
                                    onChanged: (value) async {
                                      if (value == null) return;
                                      try {
                                        await c.setTheme(value);
                                      } catch (error) {
                                        if (context.mounted) {
                                          showFailure(context, error);
                                        }
                                      }
                                    },
                                  ),
                            ),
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
                                      if (context.mounted) {
                                        showFailure(context, e);
                                      }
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
                                      if (context.mounted) {
                                        showFailure(context, e);
                                      }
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
                                    if (context.mounted) {
                                      showFailure(context, error);
                                    }
                                  }
                                },
                              ),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.currency_exchange_rounded,
                              ),
                              title: Text('Currency · ${c.state.currencyCode}'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: () => showLicensePage(
                          context: context,
                          applicationName: 'Hisaab Alpha',
                        ),
                        child: const Text('Licences'),
                      ),
                      if (c.isDemo)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            widget.onExitDemo?.call();
                          },
                          child: const Text('Leave demo'),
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
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Stay'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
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
              ),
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
                          if (_compact)
                            Text(
                              ['Hisaab', 'People', 'Money'][_tab],
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          Row(
                            children: [
                              if (_tab == 0 && !_compact) ...[
                                const BrandMark(size: 34),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: _compact
                                    ? const SizedBox.shrink()
                                    : Text(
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
                                icon: AvatarPortrait(
                                  seed: c.profileAvatarSeed,
                                  colorHex: c.profileColor,
                                  photo: c.profilePhoto,
                                  size: 36,
                                ),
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
                            duration: HisaabMotion.duration(context, 280),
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
                          const SizedBox(height: 116),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: _navigation(),
      );
    },
  );

  Widget _navigation() => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(14, 6, 14, 10),
    child: Center(
      heightFactor: 1,
      child: Container(
        constraints: const BoxConstraints(maxWidth: HisaabLayout.readingWidth),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: HisaabColors.ink,
          borderRadius: BorderRadius.circular(29),
          boxShadow: [
            BoxShadow(
              color: HisaabColors.ink.withValues(alpha: .17),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Semantics(
                      selected: _tab == i,
                      child: HisaabPress(
                        child: AnimatedContainer(
                          duration: HisaabMotion.duration(context, 250),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: _tab == i
                                ? HisaabColors.violet
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(21),
                          ),
                          child: TextButton(
                            onPressed: () => _selectTab(i),
                            style: TextButton.styleFrom(
                              foregroundColor: _tab == i
                                  ? Colors.white
                                  : const Color(0xFFBFB5D2),
                              padding: const EdgeInsets.symmetric(
                                vertical: 11,
                                horizontal: 4,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedScale(
                                  scale: _tab == i ? 1.08 : 1,
                                  duration: HisaabMotion.duration(context, 230),
                                  curve: Curves.easeOutCubic,
                                  child: Icon(
                                    [
                                      _tab == 0
                                          ? Icons.home_rounded
                                          : Icons.home_outlined,
                                      _tab == 1
                                          ? Icons.people_rounded
                                          : Icons.people_outline_rounded,
                                      _tab == 2
                                          ? Icons.account_balance_wallet_rounded
                                          : Icons.wallet_outlined,
                                    ][i],
                                    size: 23,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  ['Home', 'People', 'Money'][i],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!_largeNavigation) ...[
                  const SizedBox(width: 8),
                  _addButton(),
                ],
              ],
            ),
            if (_largeNavigation)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: HisaabPress(
                    child: Tooltip(
                      message: 'Add a record',
                      child: FilledButton.icon(
                        onPressed: c.recoverySealed ? null : _add,
                        style: FilledButton.styleFrom(
                          backgroundColor: HisaabColors.mango,
                          foregroundColor: HisaabColors.ink,
                          minimumSize: const Size(48, 56),
                        ),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _addButton() => HisaabPress(
    child: IconButton.filled(
      tooltip: 'Add a record',
      onPressed: c.recoverySealed ? null : _add,
      style: IconButton.styleFrom(
        backgroundColor: HisaabColors.mango,
        foregroundColor: HisaabColors.ink,
        minimumSize: const Size(54, 60),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(21)),
      ),
      icon: const Icon(Icons.add_rounded, size: 29),
    ),
  );

  Future<void> _compose(MovementKind kind) async {
    if (c.recoverySealed) return;
    if (c.state.accounts.values.every((a) => a.archived)) {
      await accountForm(context, c);
    }
    if (!mounted || c.state.accounts.values.every((a) => a.archived)) return;
    await entryForm(context, c, kind: kind);
  }

  Widget _quickMoves() => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(14) > 20
          ? 2
          : 4;
      final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
      const moves = [
        (
          MovementKind.expense,
          'Spend',
          Icons.north_east_rounded,
          HisaabColors.mango,
        ),
        (
          MovementKind.income,
          'Earn',
          Icons.south_west_rounded,
          HisaabColors.mint,
        ),
        (MovementKind.lend, 'Lend', Icons.call_made_rounded, HisaabColors.pink),
        (
          MovementKind.transfer,
          'Move',
          Icons.swap_horiz_rounded,
          Color(0xFFDDD2FF),
        ),
      ];
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final m in moves)
            SizedBox(
              width: width,
              child: QuickMove(
                icon: m.$3,
                label: m.$2,
                color: m.$4,
                onTap: () => _compose(m.$1),
              ),
            ),
        ],
      );
    },
  );

  List<Widget> _home() {
    final totals = c.state.computeHomeTotals();
    final open = c.state.obligations.values.where((o) => !o.isClosed).toList()
      ..sort((a, b) => (a.dueDate ?? '9999').compareTo(b.dueDate ?? '9999'));
    if (c.state.accounts.isEmpty &&
        c.state.entries.isEmpty &&
        c.state.obligations.isEmpty) {
      return [
        Text(
          'A little clearer.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 20),
        HisaabArrival(
          child: EmptyState(
            icon: Icons.wallet_outlined,
            title: 'No accounts',
            action: 'Add an account',
            onAction: () => accountForm(context, c),
          ),
        ),
        const SectionTitle('Start with someone'),
        OutlinedButton.icon(
          onPressed: () => personForm(context, c),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Add person'),
        ),
      ];
    }
    return [
      if (c.reminderWarning != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Reminder needs attention',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Text(
          c.profileName.trim().isEmpty
              ? 'Make it add up.'
              : 'Hey, ${c.profileName.trim().split(' ').first}.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
      MoneyHero(
        label: 'Bank & cash',
        value: money(c, totals.bankAndCashMinor),
        secondaryLabel: 'Net worth',
        secondaryValue: money(c, totals.netWorthMinor),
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
      if (!c.recoverySealed) ...[
        const SectionTitle('Make a move'),
        HisaabArrival(milliseconds: 520, child: _quickMoves()),
      ],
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
      if (c.state.entries.any(
        (e) => [
          LedgerEntryKind.expense,
          LedgerEntryKind.recoverableExpense,
          LedgerEntryKind.billPayment,
          LedgerEntryKind.refund,
        ].contains(e.kind),
      )) ...[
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
      ],
      if (c.state.budgetRules.isNotEmpty) ...[
        const SizedBox(height: 16),
        BudgetOverview(controller: c),
      ],
    ];
  }

  Widget _balanceTile(
    String label,
    BigInt amount,
    Color color,
    IconData icon,
    VoidCallback onTap,
  ) => HisaabPress(
    child: Material(
      color: color.withValues(
        alpha: Theme.of(context).brightness == Brightness.dark ? .9 : .55,
      ),
      borderRadius: BorderRadius.circular(25),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .65),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: HisaabColors.ink, size: 22),
              ),
              const SizedBox(height: 16),
              Text(
                label,
                style: const TextStyle(
                  color: HisaabColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
              BalanceValue(money(c, amount), size: 23, color: HisaabColors.ink),
            ],
          ),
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
      for (final (index, person) in people.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: HisaabArrival(
            key: ValueKey('person-${person.id}'),
            milliseconds: 420 + (index < 5 ? index : 5) * 35,
            child: _personCard(person),
          ),
        ),
    ];
  }

  Widget _personCard(Person person) {
    final summary = c.state.personSummary(person.id);
    return HisaabPress(
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _person(person),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PersonAvatar(person, size: 54),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            person.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (person.relationship.isNotEmpty)
                            Text(
                              person.relationship,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_outward_rounded, size: 18),
                  ],
                ),
                const SizedBox(height: 15),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (summary.owedToYouMinor > BigInt.zero)
                      _personBalance(
                        'Owes you',
                        summary.owedToYouMinor,
                        HisaabColors.green,
                        HisaabColors.mint,
                      ),
                    if (summary.youOweMinor > BigInt.zero)
                      _personBalance(
                        'You owe',
                        summary.youOweMinor,
                        HisaabColors.rose,
                        HisaabColors.pink,
                      ),
                    if (summary.allSettled)
                      const Text(
                        'All clear',
                        style: TextStyle(
                          color: HisaabColors.green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                if (!c.recoverySealed && !summary.allSettled) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (summary.owedToYouMinor > BigInt.zero)
                        OutlinedButton.icon(
                          onPressed: () => entryForm(
                            context,
                            c,
                            kind: MovementKind.receive,
                            personId: person.id,
                          ),
                          icon: const Icon(Icons.south_west_rounded, size: 17),
                          label: const Text('Receive'),
                        ),
                      if (summary.youOweMinor > BigInt.zero)
                        OutlinedButton.icon(
                          onPressed: () => entryForm(
                            context,
                            c,
                            kind: MovementKind.repay,
                            personId: person.id,
                          ),
                          icon: const Icon(Icons.north_east_rounded, size: 17),
                          label: const Text('Pay'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _personBalance(String label, BigInt amount, Color ink, Color tint) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: .28),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Text(
          '$label ${money(c, amount)}',
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark ? tint : ink,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      );

  Widget _moneyTools() => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth >= 300 &&
              MediaQuery.textScalerOf(context).scale(14) <= 20
          ? 3
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(
            width: width,
            child: QuickMove(
              icon: Icons.receipt_long_outlined,
              label: 'Bills',
              color: HisaabColors.mango,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BillsPage(controller: c),
                ),
              ),
            ),
          ),
          SizedBox(
            width: width,
            child: QuickMove(
              icon: Icons.donut_large_rounded,
              label: 'Budgets',
              color: HisaabColors.mint,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BudgetsPage(controller: c),
                ),
              ),
            ),
          ),
          SizedBox(
            width: width,
            child: QuickMove(
              icon: Icons.history_rounded,
              label: 'History',
              color: const Color(0xFFDDD2FF),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ActivityPage(controller: c),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  List<Widget> _money() {
    final accounts = c.state.accounts.values.where((a) => !a.archived).toList();
    final total = c.state.accounts.values.fold(
      BigInt.zero,
      (sum, a) => sum + a.balanceMinor,
    );
    return [
      MoneyHero(
        label: 'Across your accounts',
        value: money(c, total),
        secondaryLabel: 'Your pockets',
        secondaryValue: '${accounts.length} accounts · ${c.state.currencyCode}',
      ),
      const SectionTitle('Plan & track'),
      _moneyTools(),
      SectionTitle(
        'Your accounts',
        action: 'Add account',
        onAction: () => accountForm(context, c),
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
          child: WalletCard(
            name: a.name,
            kind: kindLabel(a.kind),
            value: money(c, a.balanceMinor),
            icon: accountIcon(a.kind),
            color: accountColor(a.kind),
            onTap: () => _account(a),
          ),
        ),
      if (c.state.accounts.values.any((a) => a.balanceMinor > BigInt.zero)) ...[
        const SectionTitle('Where your money is'),
        _holdings(),
      ],
    ];
  }
}
