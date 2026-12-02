import 'ui/device_lock_gate.dart';

import 'dart:async';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'application/finance_controller.dart';
import 'domain/money.dart';
import 'ui/design.dart';
import 'ui/shell.dart';
import 'ui/backup_page.dart';

class HisaabApp extends StatefulWidget {
  const HisaabApp({
    super.key,
    this.controller,
    this.onSignOut,
    this.onExitDevice,
  });
  final FinanceController? controller;
  final Future<void> Function()? onSignOut;
  final VoidCallback? onExitDevice;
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
            if (_active?.sync?.requiresSignIn == true) {
              return Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 48),
                          const SizedBox(height: 20),
                          const Text(
                            'Account access needs verification. Your retained device records stay protected.',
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
                    key: ValueKey(_active!.activeVaultId),
                    lock: _active!.deviceLock!,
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
                        const Text(
                          'Your protected space could not open. Nothing has been reset or deleted.',
                        ),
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
                      const SizedBox(height: 52),
                      Text(
                        'Your money.\nA clearer picture.',
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'What you have. What you owe. What comes next.',
                      ),
                      const SizedBox(height: 32),
                      const Surface(
                        color: Color(0xFFDDD5FB),
                        child: _WelcomeIllustration(),
                      ),
                      const SizedBox(height: 32),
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
                      Text(
                        _personal?.activeOwnerId == FinanceController.ownerId
                            ? 'Device alpha · saved on this phone. Online sync is not connected.'
                            : 'Signed in · saved on this phone. Online sync is not connected.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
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

class _WelcomeIllustration extends StatelessWidget {
  const _WelcomeIllustration();
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'A LITTLE MORE CLARITY',
        style: TextStyle(
          color: HisaabColors.ink,
          fontSize: 11,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 24),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              height: 80,
              decoration: BoxDecoration(
                color: HisaabColors.violet,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.wallet_outlined,
                size: 32,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                color: HisaabColors.mint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.south_west_rounded,
                size: 36,
                color: HisaabColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 100,
              decoration: BoxDecoration(
                color: HisaabColors.mango,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.north_east_rounded,
                size: 36,
                color: HisaabColors.ink,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      const Text(
        'All the pieces, together.',
        style: TextStyle(color: HisaabColors.ink, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
