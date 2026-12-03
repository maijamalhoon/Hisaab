import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../application/device_migration.dart';
import '../application/finance_controller.dart';
import '../domain/money.dart';
import '../sync/canonical_sync.dart';
import 'design.dart';
import 'device_lock_gate.dart';
import '../hisaab_app.dart';

class DeviceMigrationPage extends StatefulWidget {
  const DeviceMigrationPage({
    super.key,
    required this.source,
    required this.target,
    required this.transport,
    required this.isCurrentOwner,
    required this.onComplete,
    required this.onSkip,
    this.onlineReady = const bool.fromEnvironment('HISAAB_SYNC_READY'),
    this.accountLabel,
  });
  final FinanceController source, target;
  final bool onlineReady;
  final String? accountLabel;
  final CanonicalTransport transport;
  final bool Function(String owner) isCurrentOwner;
  final Future<void> Function() onComplete, onSkip;
  @override
  State<DeviceMigrationPage> createState() => _DeviceMigrationPageState();
}

class _DeviceMigrationPageState extends State<DeviceMigrationPage>
    with WidgetsBindingObserver {
  late DeviceMigration _migration;
  DeviceMigrationPreview? _preview;
  final _pin = TextEditingController(), _repeat = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false, _interrupted = false, _reveal = false;
  int _pinLength = 6;
  String? _error;
  void _newMigration() {
    _migration = DeviceMigration(
      source: widget.source,
      target: widget.target,
      transport: widget.transport,
      isCurrentOwner: widget.isCurrentOwner,
    );
  }

  @override
  void initState() {
    super.initState();
    _newMigration();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _migration.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _pin.dispose();
    _repeat.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      widget.source.deviceLock?.lock();
      widget.target.deviceLock?.lock();
      _migration.cancel();
      _pin.clear();
      _repeat.clear();
      if (mounted) {
        setState(() {
          _interrupted = true;
          _preview = null;
        });
      }
    }
  }

  Future<void> _review() async {
    if (_busy || !widget.onlineReady) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_interrupted) {
        _migration.cancel();
        _newMigration();
        _interrupted = false;
      }
      final preview = await _migration.prepare();
      if (mounted && !_interrupted) {
        setState(() => _preview = preview);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = _message(
            e,
            'Connect and verify account access to review this copy.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() async {
    if (_busy || _preview == null || !widget.onlineReady) return;
    if (_needsPin &&
        (_pin.text.length != _pinLength || _pin.text != _repeat.text)) {
      setState(
        () => _error = 'Enter and confirm the same $_pinLength-digit PIN.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_needsPin) await widget.target.deviceLock!.configure(_pin.text);
      if (_interrupted) return;
      await _migration.accept(_preview!);
      if (mounted && !_interrupted) await widget.onComplete();
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = _message(
            e,
            'Migration was interrupted. Your original is kept; retry with this account.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _needsPin =>
      widget.source.deviceLock?.enabled == true &&
      widget.target.deviceLock?.enabled != true;
  String _message(Object error, String fallback) =>
      error is SyncAdmissionRequired
      ? 'Account sync is not enabled. Your original is kept.'
      : error is StateError
      ? error.message
      : fallback;
  @override
  Widget build(BuildContext context) {
    if (widget.target.accountDeleted) {
      return Scaffold(
        appBar: AppBar(title: const Text('Account deleted')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text('This account is no longer available.'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : () => unawaited(widget.onSkip()),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      );
    }
    Widget content = Scaffold(
      appBar: AppBar(title: const Text('Device records')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  !widget.onlineReady
                      ? 'Your device records'
                      : _preview == null
                      ? widget.source.deviceMigrationOwner != null
                            ? 'Finish moving your records'
                            : 'Bring your device records'
                      : 'Review this copy',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                if (widget.accountLabel?.isNotEmpty == true)
                  VisualFact(
                    icon: Icons.account_circle_outlined,
                    label: 'Account',
                    value: widget.accountLabel,
                  ),
                const VisualFact(
                  icon: Icons.phone_android_rounded,
                  label: 'Original kept',
                  value: 'Your original records stay on this device',
                ),
                const VisualFact(
                  icon: Icons.lock_outline_rounded,
                  label: 'One account',
                  value: 'No automatic merge with other account records',
                ),
                if (!widget.onlineReady)
                  const VisualFact(
                    icon: Icons.cloud_off_outlined,
                    label: 'Sync not enabled',
                    value: 'Keep using the original copy',
                  ),
                if (widget.source.deviceMigrationOwner != null &&
                    _preview?.alreadyOnline != true)
                  const VisualFact(
                    icon: Icons.pending_actions_outlined,
                    label: 'Move pending',
                    value: 'Original is read-only · Retry with this account',
                  ),
                if (_preview == null && widget.onlineReady) ...[
                  if (_interrupted)
                    const Text(
                      'Migration paused when you left the app. Unlock and review again.',
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _review,
                    child: const Text('Review device copy'),
                  ),
                ] else if (_preview != null && widget.onlineReady) ...[
                  if (_preview!.alreadyOnline)
                    const VisualFact(
                      icon: Icons.cloud_done_outlined,
                      label: 'Already saved online',
                      value: 'Finish opening the account copy',
                    ),
                  VisualFact(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Accounts',
                    value: '${_preview!.state.accounts.length}',
                  ),
                  VisualFact(
                    icon: Icons.people_outline_rounded,
                    label: 'People',
                    value: '${_preview!.state.people.length}',
                  ),
                  VisualFact(
                    icon: Icons.history_rounded,
                    label: 'History',
                    value: '${_preview!.state.entries.length}',
                  ),
                  VisualFact(
                    icon: Icons.receipt_long_outlined,
                    label: 'Debts & bills',
                    value: '${_preview!.state.obligations.length}',
                  ),
                  VisualFact(
                    icon: Icons.pie_chart_outline_rounded,
                    label: 'Budget rules',
                    value: '${_preview!.state.budgetRules.length}',
                  ),
                  if (_preview!.state.entries.isNotEmpty)
                    VisualFact(
                      icon: Icons.date_range_rounded,
                      label: 'History dates',
                      value: _historyDates(context),
                    ),
                  ..._totals(),
                  if (widget.source.hideAmounts)
                    TextButton(
                      onPressed: () => setState(() => _reveal = !_reveal),
                      child: Text(_reveal ? 'Hide amounts' : 'Show amounts'),
                    ),
                  const VisualFact(
                    icon: Icons.notifications_off_outlined,
                    label: 'Reminders',
                    value: 'Enable them again in the account copy',
                  ),
                  if (_needsPin) ...[
                    const SizedBox(height: 16),
                    const Text('Protect the account copy'),
                    DropdownButton<int>(
                      value: _pinLength,
                      items: const [
                        DropdownMenuItem(value: 6, child: Text('6-digit PIN')),
                        DropdownMenuItem(value: 4, child: Text('4-digit PIN')),
                      ],
                      onChanged: _busy
                          ? null
                          : (value) => setState(() {
                              _pinLength = value!;
                              _pin.clear();
                              _repeat.clear();
                            }),
                    ),
                    for (final item in [
                      (_pin, 'New PIN'),
                      (_repeat, 'Confirm PIN'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                          controller: item.$1,
                          enabled: !_busy,
                          obscureText: true,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(_pinLength),
                          ],
                          decoration: InputDecoration(labelText: item.$2),
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _accept,
                    child: Text(
                      _preview!.alreadyOnline
                          ? 'Open account copy'
                          : 'Move to account',
                    ),
                  ),
                ],
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: const Text('Original device copy'),
                              ),
                              body: HisaabApp(controller: widget.source),
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('View original copy'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => unawaited(widget.onSkip()),
                  child: const Text('Keep separate'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (widget.source.deviceLock != null) {
      content = DeviceLockGate(lock: widget.source.deviceLock!, child: content);
    }
    if (widget.target.deviceLock != null) {
      content = DeviceLockGate(lock: widget.target.deviceLock!, child: content);
    }
    return content;
  }

  List<Widget> _totals() {
    final state = _preview!.state, t = state.computeHomeTotals();
    String amount(BigInt n) => widget.source.hideAmounts && !_reveal
        ? '••••'
        : '${state.currencyCode} ${MoneyCodec.toDecimalString(n)}';
    return [
      VisualFact(
        icon: Icons.account_balance_outlined,
        label: 'Bank & cash',
        value: amount(t.bankAndCashMinor),
      ),
      VisualFact(
        icon: Icons.call_received_rounded,
        label: 'You are owed',
        value: amount(t.owedToYouMinor),
      ),
      VisualFact(
        icon: Icons.call_made_rounded,
        label: 'You owe',
        value: amount(t.youOweMinor),
      ),
      VisualFact(
        icon: Icons.equalizer_rounded,
        label: 'Net worth',
        value: amount(t.netWorthMinor),
      ),
    ];
  }

  String _historyDates(BuildContext context) {
    final dates = _preview!.state.entries.map((e) => e.effectiveDate).toList()
      ..sort();
    return dates.first == dates.last
        ? friendlyDate(context, dates.first)
        : '${friendlyDate(context, dates.first)} – ${friendlyDate(context, dates.last)}';
  }
}
