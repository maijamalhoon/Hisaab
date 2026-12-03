import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../application/finance_controller.dart';
import '../data/local_database.dart' show DeletedVaultException;
import '../hisaab_app.dart';
import '../ui/design.dart';
import 'account_access.dart';
import 'recovery_identity.dart';

class AccountGate extends StatefulWidget {
  const AccountGate({
    super.key,
    required this.access,
    this.emailReady = false,
    this.googleReady = false,
    this.recoveryIdentityFactory,
    this.openVault = FinanceController.openDevice,
  });
  final AccountAccess access;
  final bool emailReady;
  final bool googleReady;
  final RecoveryIdentity Function(String owner, String deviceVault)?
  recoveryIdentityFactory;
  final Future<FinanceController> Function({String? authenticatedOwnerId})
  openVault;
  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  StreamSubscription<String?>? _identities;
  FinanceController? _vault;
  String? _owner;
  int _generation = 0;
  bool _opening = false;
  bool _legacy = false;
  String? _error;
  bool _deleted = false;
  @override
  void initState() {
    super.initState();
    _identities = widget.access.identities.listen(
      _identity,
      onError: (Object _) {
        if (mounted) setState(() => _error = 'Account connection interrupted.');
      },
    );
    unawaited(_identity(widget.access.userId));
  }

  Future<void> _identity(String? owner) async {
    if (owner == _owner && (_vault != null || _opening)) return;
    final generation = ++_generation;
    final previous = _vault;
    setState(() {
      _owner = owner;
      _vault = null;
      _opening = owner != null;
      _legacy = false;
      _error = null;
      _deleted = false;
    });
    // Keep its handle alive until old route descendants have been unmounted.
    await WidgetsBinding.instance.endOfFrame;
    if (previous != null) {
      try {
        await previous.pauseReminders();
      } catch (_) {
        /* Close the private vault even when the OS rejects cancellation. */
      }
      await previous.close();
      previous.dispose();
    }
    if (owner == null || !mounted || generation != _generation) return;
    FinanceController? opened;
    try {
      opened = await widget.openVault(authenticatedOwnerId: owner);
      if (!mounted || generation != _generation) {
        await opened.close();
        opened.dispose();
        return;
      }
      setState(() {
        _vault = opened;
        _opening = false;
      });
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() {
          _opening = false;
          _deleted = e is DeletedVaultException;
          _error = _deleted ? 'Account deleted' : 'Records unavailable · Retry';
        });
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.access.signOut();
      await _identity(null);
    } catch (_) {
      if (mounted) setState(() => _error = 'Sign-out failed · Retry');
    }
  }

  Future<void> _replaceRecovery(FinanceController? replacement) async {
    final owner = _owner;
    if (!mounted ||
        _opening ||
        owner == null ||
        widget.access.userId != owner ||
        (replacement != null && replacement.activeOwnerId != owner)) {
      if (replacement != null) {
        await replacement.close();
        replacement.dispose();
      }
      return;
    }
    final generation = ++_generation;
    final previous = _vault;
    setState(() {
      _vault = null;
      _opening = true;
      _error = null;
    });
    FinanceController? opened = replacement;
    try {
      await WidgetsBinding.instance.endOfFrame;
      await previous?.close();
      previous?.dispose();
      if (!mounted || generation != _generation) {
        if (opened != null) {
          await opened.close();
          opened.dispose();
        }
        return;
      }
      opened ??= await widget.openVault(authenticatedOwnerId: owner);
      if (!mounted ||
          generation != _generation ||
          widget.access.userId != owner) {
        await opened.close();
        opened.dispose();
        return;
      }
      await opened.activateDeviceServices();
      if (!mounted ||
          generation != _generation ||
          widget.access.userId != owner) {
        await opened.close();
        opened.dispose();
        return;
      }
      setState(() {
        _vault = opened;
        _opening = false;
      });
    } catch (_) {
      if (opened != null) {
        await opened.close();
        opened.dispose();
      }
      if (mounted && generation == _generation) {
        setState(() {
          _opening = false;
          _error = 'Records unavailable · Retry';
        });
      }
    }
  }

  @override
  void dispose() {
    ++_generation;
    unawaited(_identities?.cancel());
    unawaited(_vault?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_legacy) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _legacy = false);
        },
        child: HisaabApp(
          key: const ValueKey('legacy-device-alpha'),
          onExitDevice: () => setState(() => _legacy = false),
        ),
      );
    }
    if (_vault != null) {
      return HisaabApp(
        key: ValueKey('$_owner:${_vault!.deviceVaultId}'),
        controller: _vault,
        onSignOut: _signOut,
        onRecovered: _replaceRecovery,
        onReopen: () => _replaceRecovery(null),
        recoveryIdentityFactory: widget.recoveryIdentityFactory == null
            ? null
            : () => widget.recoveryIdentityFactory!(
                _owner!,
                _vault!.deviceVaultId,
              ),
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: hisaabTheme(Brightness.light),
      darkTheme: hisaabTheme(Brightness.dark),
      home: _opening
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _owner != null
          ? Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _deleted
                              ? Icons.delete_outline_rounded
                              : Icons.lock_outline_rounded,
                          size: 48,
                        ),
                        Text(_error ?? 'Your records are kept.'),
                        if (!_deleted)
                          FilledButton(
                            onPressed: () => _identity(_owner),
                            child: const Text('Try again'),
                          ),
                        TextButton(
                          onPressed: _signOut,
                          child: const Text('Sign out'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : EmailAccessPage(
              access: widget.access,
              emailReady: widget.emailReady,
              googleReady: widget.googleReady,
              onDeviceAlpha: () => setState(() => _legacy = true),
            ),
    );
  }
}

class EmailAccessPage extends StatefulWidget {
  const EmailAccessPage({
    super.key,
    required this.access,
    required this.onDeviceAlpha,
    this.emailReady = false,
    this.googleReady = false,
  });
  final AccountAccess access;
  final VoidCallback onDeviceAlpha;
  final bool emailReady;
  final bool googleReady;
  @override
  State<EmailAccessPage> createState() => _EmailAccessPageState();
}

class _EmailAccessPageState extends State<EmailAccessPage> {
  late final _draft = EmailCodeDraft(widget.access);
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _googleBusy = false;
  bool get _busy => _draft.busy || _googleBusy;

  Future<void> _sendEmail(String address) async {
    if (_busy || !widget.emailReady) return;
    await _draft.send(address);
  }

  Future<void> _openGoogle() async {
    if (_busy || !widget.googleReady || widget.access is! GoogleAccess) return;
    setState(() => _googleBusy = true);
    try {
      await (widget.access as GoogleAccess).signInGoogle();
    } catch (e) {
      if (mounted) showFailure(context, accessError(e));
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  void dispose() {
    _draft.dispose();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListenableBuilder(
            listenable: _draft,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.all(28),
              children: [
                const SizedBox(height: 28),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: HisaabArrival(child: BrandMark(size: 56)),
                ),
                const SizedBox(height: 36),
                Text(
                  _draft.sent ? 'Enter code' : 'Welcome',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 16),
                if (_draft.sent) ...[
                  Text(_draft.email),
                  const SizedBox(height: 24),
                  TextField(
                    key: const Key('auth-code'),
                    controller: _code,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    maxLength: _draft.codeLength,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: '${_draft.codeLength}-digit code',
                    ),
                    onChanged: _draft.codeChanged,
                  ),
                  if (_draft.busy) const Text('Verifying…'),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _busy || _draft.resendSeconds > 0
                        ? null
                        : () {
                            _code.clear();
                            unawaited(_draft.send(_draft.email));
                          },
                    child: Text(
                      _draft.resendSeconds > 0
                          ? 'Resend in ${_draft.resendSeconds}s'
                          : 'Send a new code',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () {
                            _code.clear();
                            _draft.changeEmail();
                          },
                    child: const Text('Change email'),
                  ),
                ] else ...[
                  const SizedBox(height: 24),
                  TextField(
                    key: const Key('auth-email'),
                    controller: _email,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Email'),
                    onSubmitted: widget.emailReady && !_busy
                        ? _sendEmail
                        : null,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed:
                        _busy || !widget.emailReady || _draft.resendSeconds > 0
                        ? null
                        : () => _sendEmail(_email.text),
                    child: Text(
                      _draft.busy
                          ? 'Sending…'
                          : _draft.resendSeconds > 0
                          ? 'Continue in ${_draft.resendSeconds}s'
                          : 'Continue with email',
                    ),
                  ),
                ],
                if (!_draft.sent && widget.access is GoogleAccess)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.login_rounded),
                    label: Text(
                      _googleBusy ? 'Opening Google…' : 'Continue with Google',
                    ),
                    onPressed: _busy || !widget.googleReady
                        ? null
                        : _openGoogle,
                  ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: LinearProgressIndicator(),
                  ),
                if (_draft.error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _draft.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 28),
                VisualFact(
                  icon: widget.emailReady
                      ? Icons.phone_android_rounded
                      : Icons.mail_outline_rounded,
                  label: widget.emailReady
                      ? 'Device only'
                      : 'Email unavailable',
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _busy ? null : widget.onDeviceAlpha,
                  child: const Text('Open device alpha / demo'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
