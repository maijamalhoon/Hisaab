import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../application/vault_recovery.dart';
import '../auth/account_access.dart';
import '../auth/recovery_identity.dart';
import '../data/backup_files.dart';
import '../data/portable_backup.dart';
import '../domain/money.dart';
import 'design.dart';

enum _RecoveryStep { choose, backup, email, review }

class VaultRecoveryPage extends StatefulWidget {
  const VaultRecoveryPage({
    super.key,
    required this.original,
    required this.onCancel,
    required this.onRecovered,
    required this.onReopen,
    this.identityFactory,
    this.files = const DeviceBackupFiles(),
    this.recoveryFactory,
  });
  final FinanceController original;
  final VoidCallback onCancel;
  final Future<void> Function(FinanceController) onRecovered;
  final Future<void> Function() onReopen;
  final RecoveryIdentity Function()? identityFactory;
  final BackupFiles files;
  final VaultRecovery Function()? recoveryFactory;
  @override
  State<VaultRecoveryPage> createState() => _VaultRecoveryPageState();
}

class _VaultRecoveryPageState extends State<VaultRecoveryPage>
    with WidgetsBindingObserver {
  late VaultRecovery _recovery;
  RecoveryIdentity? _identity;
  EmailCodeDraft? _codeDraft;
  final _email = TextEditingController(), _code = TextEditingController();
  final _backupKey = TextEditingController();
  final _pin = TextEditingController(), _confirm = TextEditingController();
  _RecoveryStep _step = _RecoveryStep.choose;
  String? _encrypted, _error;
  bool _busy = false, _acknowledged = false, _interrupted = false;
  bool _foreground = true;
  int _pinLength = 6;

  @override
  void initState() {
    super.initState();
    _recovery =
        widget.recoveryFactory?.call() ??
        VaultRecovery(original: widget.original);
    WidgetsBinding.instance.addObserver(this);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      final sensitive =
          _step == _RecoveryStep.review ||
          (_step == _RecoveryStep.backup &&
              (_busy || _backupKey.text.isNotEmpty)) ||
          (_step == _RecoveryStep.email &&
              (_identity?.permit != null ||
                  (_codeDraft?.busy == true && _codeDraft?.sent == true)));
      _recovery.invalidateIdentity();
      _identity?.permit?.invalidate();
      _backupKey.clear();
      _code.clear();
      _pin.clear();
      _confirm.clear();
      if (mounted && sensitive) setState(() => _interrupted = true);
    }
  }

  Future<void> _closeIdentity() async {
    try {
      await _identity?.close();
    } catch (_) {
      // Never log credentials or let a network sign-out error reveal the vault.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _codeDraft?.dispose();
    for (final field in [_email, _code, _backupKey, _pin, _confirm]) {
      field.dispose();
    }
    unawaited(_recovery.cancel().catchError((Object _) {}));
    unawaited(_closeIdentity());
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!_foreground || _busy || _codeDraft?.busy == true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error) {
            RecoveryPublicationUnknown() => 'Reopen your records to check the saved recovery. Both copies are kept.',
            BackupProblem() => error.message,
            StateError() => error.message.toString(),
            _ => 'Recovery unavailable. Your original records are kept.',
          },
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickBackup() => _run(() async {
    final file = await widget.files.pickBackup();
    if (file == null || !mounted) return;
    _encrypted = file;
    setState(() => _step = _RecoveryStep.backup);
  });

  void _verifyEmail() {
    if (_busy || widget.identityFactory == null) return;
    try {
      _identity = widget.identityFactory!();
      _codeDraft = EmailCodeDraft(_identity!)..addListener(_changed);
      setState(() => _step = _RecoveryStep.email);
    } catch (_) {
      setState(
        () => _error = 'Online recovery unavailable. Use a backup and key.',
      );
    }
  }

  Future<void> _codeChanged(String code) async {
    final draft = _codeDraft;
    if (draft == null || _busy) return;
    await draft.codeChanged(code);
    if (!mounted || _identity?.permit == null || _busy) return;
    if (!_foreground || _interrupted) {
      _identity?.permit?.invalidate();
      setState(() => _interrupted = true);
      return;
    }
    await _run(() async {
      await _recovery.prepareOnline(_identity!.permit!);
      if (mounted) {
        setState(() {
          _step = _RecoveryStep.review;
          if (!_foreground) _interrupted = true;
        });
      }
    });
  }

  Future<void> _cancel() => _run(() async {
    await _recovery.cancel();
    if (mounted) widget.onCancel();
  });

  Future<void> _restart() => _run(() async {
    await _recovery.cancel();
    await _closeIdentity();
    _codeDraft?.dispose();
    _codeDraft = null;
    _identity = null;
    _recovery =
        widget.recoveryFactory?.call() ??
        VaultRecovery(original: widget.original);
    _encrypted = null;
    for (final field in [_code, _backupKey, _pin, _confirm]) {
      field.clear();
    }
    if (mounted) {
      setState(() {
        _step = _RecoveryStep.choose;
        _interrupted = false;
        _acknowledged = false;
      });
    }
  });

  Widget _secret(
    TextEditingController field,
    String label, {
    bool pin = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: field,
      obscureText: true,
      enableSuggestions: false,
      autocorrect: false,
      enabled: !_busy,
      keyboardType: pin ? TextInputType.number : TextInputType.visiblePassword,
      inputFormatters: pin ? [FilteringTextInputFormatter.digitsOnly] : null,
      maxLength: pin ? _pinLength : null,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final draft = _codeDraft;
    final disabled = _busy || draft?.busy == true;
    final target = _recovery.preview;
    final totals = target?.state.computeHomeTotals();
    final mustReopen = _recovery.requiresReopen;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !disabled && !mustReopen) unawaited(_cancel());
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Recover access'),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(
                    Icons.lock_reset_rounded,
                    size: 48,
                    color: HisaabColors.violet,
                  ),
                  const SizedBox(height: 20),
                  if (_busy || draft?.busy == true)
                    const LinearProgressIndicator(),
                  if (_error != null || draft?.error != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          _error ?? draft!.error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  if (mustReopen)
                    FilledButton(
                      onPressed: disabled ? null : widget.onReopen,
                      child: const Text('Reopen records'),
                    )
                  else if (_interrupted) ...[
                    const Text(
                      'Recovery paused when you left the app. Verify again to continue.',
                    ),
                    FilledButton(
                      onPressed: disabled ? null : _restart,
                      child: const Text('Start again'),
                    ),
                  ] else ...[
                    if (_step == _RecoveryStep.choose) ...[
                      Text(
                        'Your original stays locked',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Recovery creates a separate protected copy. It keeps your original records and PIN.',
                      ),
                      const SizedBox(height: 16),
                      if (widget.identityFactory != null) ...[
                        const Text(
                          'Verify your account to recover records saved online. Unsynced changes remain in the original and need its PIN, biometrics, or a valid backup and recovery key.',
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: disabled ? null : _verifyEmail,
                          child: const Text('Verify email'),
                        ),
                      ],
                      OutlinedButton.icon(
                        onPressed: disabled ? null : _pickBackup,
                        icon: const Icon(Icons.key_rounded),
                        label: const Text('Use backup and key'),
                      ),
                      if (widget.identityFactory == null)
                        const Text(
                          'Use a saved encrypted backup and its recovery key. Without them, unlock the original with its PIN or biometrics.',
                        ),
                    ],
                    if (_step == _RecoveryStep.backup) ...[
                      const Text('Backup selected'),
                      const SizedBox(height: 16),
                      _secret(_backupKey, 'Recovery key'),
                      FilledButton(
                        onPressed: disabled
                            ? null
                            : () => _run(() async {
                                await _recovery.prepareBackup(
                                  _encrypted!,
                                  _backupKey.text.trim(),
                                );
                                _encrypted = null;
                                _backupKey.clear();
                                if (mounted) {
                                  setState(() {
                                    _step = _RecoveryStep.review;
                                    if (!_foreground) _interrupted = true;
                                  });
                                }
                              }),
                        child: const Text('Review backup'),
                      ),
                    ],
                    if (_step == _RecoveryStep.email && draft != null) ...[
                      if (!draft.sent) ...[
                        TextField(
                          controller: _email,
                          enabled: !disabled,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Account email',
                          ),
                        ),
                        FilledButton(
                          onPressed: disabled || draft.resendSeconds > 0
                              ? null
                              : () => draft.send(_email.text),
                          child: Text(
                            draft.resendSeconds > 0
                                ? 'Continue in ${draft.resendSeconds}s'
                                : 'Send code',
                          ),
                        ),
                      ] else ...[
                        Text(draft.email),
                        TextField(
                          controller: _code,
                          enabled: !disabled,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          maxLength: draft.codeLength,
                          decoration: InputDecoration(
                            labelText: '${draft.codeLength}-digit code',
                          ),
                          onChanged: _codeChanged,
                        ),
                        TextButton(
                          onPressed: disabled || draft.resendSeconds > 0
                              ? null
                              : () {
                                  _code.clear();
                                  unawaited(draft.send(draft.email));
                                },
                          child: Text(
                            draft.resendSeconds > 0
                                ? 'Resend in ${draft.resendSeconds}s'
                                : 'Send a new code',
                          ),
                        ),
                        TextButton(
                          onPressed: disabled
                              ? null
                              : () {
                                  _code.clear();
                                  draft.changeEmail();
                                },
                          child: const Text('Change email'),
                        ),
                      ],
                    ],
                    if (_step == _RecoveryStep.review && target != null) ...[
                      Text(
                        _recovery.fromBackup
                            ? 'Review backup copy'
                            : 'Review online copy',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      for (final account in target.state.accounts.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(account.name),
                              Text(
                                '${target.state.currencyCode} ${MoneyCodec.toDecimalString(account.balanceMinor)}',
                              ),
                              Text(account.openingDate),
                            ],
                          ),
                        ),
                      Text(
                        'Accounts ${target.state.accounts.length} · People ${target.state.people.length} · Entries ${target.state.entries.length}',
                      ),
                      Text(
                        'Debts & bills ${target.state.obligations.length} · Budgets ${target.state.budgetRules.length}',
                      ),
                      Text(
                        'You are owed · ${target.state.currencyCode} ${MoneyCodec.toDecimalString(totals!.owedToYouMinor)}',
                      ),
                      Text(
                        'You owe · ${target.state.currencyCode} ${MoneyCodec.toDecimalString(totals.youOweMinor)}',
                      ),
                      Text(
                        'Net worth · ${target.state.currencyCode} ${MoneyCodec.toDecimalString(totals.netWorthMinor)}',
                      ),
                      const SizedBox(height: 16),
                      if (!_recovery.fromBackup &&
                          _recovery.retainedIntentCount > 0)
                        Text(
                          '${_recovery.retainedIntentCount} device changes were awaiting sync or review. The original keeps them; this copy contains only records confirmed online.',
                        ),
                      if (_recovery.fromBackup)
                        const Text(
                          'Changes made after this backup stay in the original.',
                        ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'I reviewed this copy. Keep the original locked.',
                        ),
                        value: _acknowledged,
                        onChanged: disabled
                            ? null
                            : (v) => setState(() => _acknowledged = v ?? false),
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 6, label: Text('6 digits')),
                          ButtonSegment(value: 4, label: Text('4 digits')),
                        ],
                        selected: {_pinLength},
                        onSelectionChanged: disabled
                            ? null
                            : (value) => setState(() {
                                _pinLength = value.single;
                                _pin.clear();
                                _confirm.clear();
                              }),
                      ),
                      const SizedBox(height: 16),
                      _secret(_pin, 'New PIN', pin: true),
                      _secret(_confirm, 'Confirm PIN', pin: true),
                      FilledButton(
                        onPressed: disabled || !_acknowledged
                            ? null
                            : () => _run(() async {
                                if (_pin.text.length != _pinLength ||
                                    _pin.text != _confirm.text) {
                                  throw StateError(
                                    'Enter matching $_pinLength-digit PINs.',
                                  );
                                }
                                final recovered = await _recovery.commit(
                                  _pin.text,
                                );
                                _pin.clear();
                                _confirm.clear();
                                await widget.onRecovered(recovered);
                              }),
                        child: const Text('Use recovered copy'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: disabled ? null : _cancel,
                      child: const Text('Back to original lock'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
