import 'dart:async';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'application/finance_controller.dart';
import 'auth/recovery_identity.dart';
import 'domain/money.dart';
import 'ui/design.dart';
import 'ui/shell.dart';
import 'ui/backup_page.dart';
import 'ui/device_lock_gate.dart';
import 'ui/vault_recovery_page.dart';

class HisaabApp extends StatefulWidget {
  const HisaabApp({
    super.key,
    this.controller,
    this.onSignOut,
    this.onExitDevice,
    this.onDeviceMigration,
    this.onRecovered,
    this.onReopen,
    this.recoveryIdentityFactory,
  });
  final FinanceController? controller;
  final Future<void> Function()? onSignOut;
  final VoidCallback? onExitDevice;
  final Future<void> Function()? onDeviceMigration;
  final Future<void> Function(FinanceController)? onRecovered;
  final Future<void> Function()? onReopen;
  final RecoveryIdentity Function()? recoveryIdentityFactory;
  @override
  State<HisaabApp> createState() => _HisaabAppState();
}

class _HisaabAppState extends State<HisaabApp> {
  FinanceController? _personal;
  FinanceController? _active;
  Object? _error;
  bool _entered = false;
  bool _busy = false;
  String _currency = 'PKR';
  bool _switchingRecovery = false;

  Future<void> _useRecovered(FinanceController recovered) async {
    if (!mounted) {
      await recovered.close();
      recovered.dispose();
      return;
    }
    if (widget.onRecovered != null) {
      await widget.onRecovered!(recovered);
      return;
    }
    if (_switchingRecovery) return;
    _switchingRecovery = true;
    try {
      final previous = _personal;
      setState(() {
        _personal = _active = recovered;
        _entered = recovered.state.hasFinancialRecords;
        _currency = recovered.state.currencyCode;
      });
      await WidgetsBinding.instance.endOfFrame;
      await previous?.close();
      previous?.dispose();
      if (mounted) await recovered.activateDeviceServices();
    } finally {
      _switchingRecovery = false;
    }
  }

  Future<void> _reopenRecovered() async {
    if (!mounted) return;
    if (widget.onReopen != null) {
      await widget.onReopen!();
      return;
    }
    if (_switchingRecovery) return;
    _switchingRecovery = true;
    try {
      final previous = _personal;
      setState(() => _personal = _active = null);
      await WidgetsBinding.instance.endOfFrame;
      await previous?.close();
      previous?.dispose();
      if (mounted) await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      _switchingRecovery = false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _personal = _active = widget.controller;
      _entered = _active!.state.hasFinancialRecords;
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    try {
      final controller = await FinanceController.openDevice();
      if (!mounted) {
        await controller.close();
        return;
      }
      setState(() {
        _personal = _active = controller;
        _entered = controller.state.hasFinancialRecords;
        _currency = controller.state.currencyCode;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _demo() async {
    setState(() => _busy = true);
    try {
      final controller = await FinanceController.demo();
      if (!mounted) {
        await controller.close();
        return;
      }
      setState(() {
        _active = controller;
        _entered = true;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'The demo could not open.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveDemo() async {
    final demo = _active;
    setState(() {
      _active = _personal;
      _entered = _personal?.state.hasFinancialRecords ?? false;
    });
    if (demo?.isDemo == true) {
      await demo!.close();
      demo.dispose();
    }
  }

  Future<void> _begin(BuildContext screenContext) async {
    setState(() => _busy = true);
    try {
      await _personal!.setCurrency(_currency);
      if (mounted) setState(() => _entered = true);
    } catch (e) {
      if (screenContext.mounted) showFailure(screenContext, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    if (_active?.isDemo == true) unawaited(_active!.close());
    if (widget.controller == null) {
      unawaited(_personal?.close() ?? Future<void>.value());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _active ?? const AlwaysStoppedAnimation<int>(0),
    builder: (context, _) => MaterialApp(
      title: 'Hisaab',
      debugShowCheckedModeBanner: false,
      theme: hisaabTheme(Brightness.light),
      darkTheme: hisaabTheme(Brightness.dark),
      themeMode: switch (_active?.themePreference) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value:
            (Theme.of(context).brightness == Brightness.dark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
                .copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Theme.of(context)
                      .colorScheme
                      .surface,
                ),
        child: ListenableBuilder(
          listenable: _active?.sync ?? const AlwaysStoppedAnimation<int>(0),
          builder: (context, _) {
            final deleted = _active?.accountDeleted == true;
            if (deleted || _active?.sync?.requiresSignIn == true) {
              return Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            deleted
                                ? Icons.delete_outline_rounded
                                : Icons.lock_outline_rounded,
                            size: 48,
                          ),
                          const SizedBox(height: 20),
                          VisualFact(
                            icon: deleted
                                ? Icons.delete_outline_rounded
                                : Icons.lock_outline_rounded,
                            label: deleted
                                ? 'Account deleted'
                                : 'Verify account',
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: widget.onSignOut,
                            child: const Text('Return to sign in'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            return _active?.deviceLock != null && _active?.isDemo != true
                ? DeviceLockGate(
                    key: ValueKey(_active!.deviceVaultId),
                    lock: _active!.deviceLock!,
                    recoveryBuilder:
                        widget.controller == null || widget.onRecovered != null
                        ? (onCancel) => VaultRecoveryPage(
                            original: _active!,
                            onCancel: onCancel,
                            onRecovered: _useRecovered,
                            onReopen: _reopenRecovered,
                            identityFactory: widget.recoveryIdentityFactory,
                          )
                        : null,
                    child: child ?? const SizedBox.shrink(),
                  )
                : child ?? const SizedBox.shrink();
          },
        ),
      ),
      home: Builder(
        builder: (context) {
          if (_active != null && _entered) {
            return HisaabShell(
              controller: _active!,
              onExitDemo: _active!.isDemo ? _leaveDemo : null,
              onSignOut: _active!.isDemo ? null : widget.onSignOut,
              onExitDevice: widget.onExitDevice,
              onDeviceMigration: widget.onDeviceMigration,
            );
          }
          if (_error != null && _active == null) {
            return Scaffold(
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const BrandMark(size: 64),
                        const SizedBox(height: 28),
                        Text(
                          'Your records are kept.',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Try again'),
                        ),
                        TextButton(
                          onPressed: _busy ? null : _demo,
                          child: const Text('Explore a separate demo'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          if (_active == null) {
            return const Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BrandMark(size: 64),
                    SizedBox(height: 24),
                    CircularProgressIndicator(),
                  ],
                ),
              ),
            );
          }
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.all(28),
                    children: [
                      const SizedBox(height: 20),
                      if (widget.onExitDevice != null)
                        TextButton.icon(
                          onPressed: widget.onExitDevice,
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Back to sign-in'),
                        ),
                      const Row(
                        children: [
                          BrandMark(size: 42),
                          SizedBox(width: 12),
                          Text(
                            'Hisaab',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.8,
                            ),
                          ),
                        ],
                      ),
                      HisaabArrival(
                        child: MoneyScene(
                          height: MediaQuery.sizeOf(context).height < 720
                              ? 96
                              : 180,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Welcome',
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'A fresh start for your money.',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 28),
                      DropdownButtonFormField<String>(
                        initialValue: _currency,
                        decoration: const InputDecoration(
                          labelText: 'Your currency',
                        ),
                        items: [
                          for (final currency in CurrencySpec.supported)
                            DropdownMenuItem(
                              value: currency.code,
                              child: Text(currency.code),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _currency = v!),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : () => _begin(context),
                        child: Text(
                          _busy ? 'Opening…' : 'Start on this device',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy ? null : _demo,
                        child: const Text('Explore a demo'),
                      ),
                      const SizedBox(height: 16),
                      if (_personal != null)
                        TextButton.icon(
                          icon: const Icon(Icons.restore_rounded),
                          label: const Text('Restore a backup'),
                          onPressed: _busy
                              ? null
                              : () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          BackupPage(controller: _personal!),
                                    ),
                                  );
                                  if (mounted) {
                                    setState(() {
                                      _entered =
                                          _personal!.state.hasFinancialRecords;
                                      _currency = _personal!.state.currencyCode;
                                    });
                                  }
                                },
                        ),
                      const VisualFact(
                        icon: Icons.phone_android_rounded,
                        label: 'Device only',
                      ),
                      if (widget.onSignOut != null)
                        TextButton(
                          onPressed: widget.onSignOut,
                          child: const Text('Sign out'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
