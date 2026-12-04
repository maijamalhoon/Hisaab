import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../security/device_lock.dart';
import 'design.dart';

class DeviceLockGate extends StatefulWidget {
  const DeviceLockGate({
    super.key,
    required this.lock,
    required this.child,
    this.recoveryBuilder,
    this.onExit,
  });
  final DeviceLock lock;
  final Widget child;
  final Widget Function(VoidCallback onCancel)? recoveryBuilder;
  final VoidCallback? onExit;
  @override
  State<DeviceLockGate> createState() => _DeviceLockGateState();
}

class _DeviceLockGateState extends State<DeviceLockGate>
    with WidgetsBindingObserver {
  bool _recovering = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Native biometric prompts can temporarily remove window focus. Hide
      // records on inactive, but invalidate pending authentication only when
      // the app actually leaves the foreground.
      widget.lock.lock(cancelPending: state != AppLifecycleState.inactive);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.lock,
    builder: (context, _) => Stack(
      children: [
        Offstage(
          offstage: widget.lock.locked || _recovering,
          child: TickerMode(
            enabled: !widget.lock.locked && !_recovering,
            child: ExcludeSemantics(
              excluding: widget.lock.locked || _recovering,
              child: widget.child,
            ),
          ),
        ),
        if (widget.lock.locked || _recovering)
          Positioned.fill(
            child: _recovering
                ? Navigator(
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => widget.recoveryBuilder!(() {
                        if (mounted) setState(() => _recovering = false);
                      }),
                    ),
                  )
                : _UnlockScreen(
                    lock: widget.lock,
                    onExit: widget.onExit,
                    onRecover: widget.recoveryBuilder == null
                        ? null
                        : () => setState(() => _recovering = true),
                  ),
          ),
      ],
    ),
  );
}

class _UnlockScreen extends StatefulWidget {
  const _UnlockScreen({required this.lock, this.onRecover, this.onExit});
  final DeviceLock lock;
  final VoidCallback? onRecover;
  final VoidCallback? onExit;
  @override
  State<_UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<_UnlockScreen> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;
  Timer? _ticker;
  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlock({bool biometric = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final success = biometric
          ? await widget.lock.unlockBiometric()
          : await widget.lock.verifyPin(_pin.text);
      if (!success && mounted) {
        setState(
          () => _error = biometric
              ? 'Use your PIN to continue.'
              : 'Incorrect PIN',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = widget.lock.waitSeconds > 0
              ? 'Try again in ${widget.lock.waitSeconds} seconds.'
              : 'Unlock failed · Use PIN',
        );
      }
    } finally {
      if (mounted) {
        _pin.clear();
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(28),
              children: [
                const Center(child: BrandMark(size: 64)),
                const SizedBox(height: 28),
                Text(
                  'Your space is locked.',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                TextField(
                  key: const Key('unlock-pin'),
                  controller: _pin,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  keyboardType: TextInputType.number,
                  maxLength: widget.lock.pinLength,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  enabled: !_busy && widget.lock.waitSeconds == 0,
                  decoration: InputDecoration(
                    labelText: '${widget.lock.pinLength}-digit PIN',
                  ),
                  onChanged: (v) {
                    if (v.length == widget.lock.pinLength) unawaited(_unlock());
                  },
                ),
                if (_busy) const LinearProgressIndicator(),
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
                if (widget.lock.waitSeconds > 0)
                  Text('Try again in ${widget.lock.waitSeconds} seconds.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy || widget.lock.waitSeconds > 0
                      ? null
                      : _unlock,
                  child: const Text('Unlock'),
                ),
                if (widget.lock.biometricEnabled)
                  OutlinedButton.icon(
                    onPressed: _busy || widget.lock.waitSeconds > 0
                        ? null
                        : () => _unlock(biometric: true),
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: const Text('Use biometrics'),
                  ),
                if (widget.onExit != null)
                  TextButton(
                    onPressed: _busy ? null : widget.onExit,
                    child: const Text('Back to current copy'),
                  ),
                if (widget.onRecover != null)
                  TextButton(
                    onPressed: _busy ? null : widget.onRecover,
                    child: const Text('Forgot PIN'),
                  )
                else
                  const ExpansionTile(
                    title: Text('Forgot PIN'),
                    children: [
                      Padding(
                        padding: EdgeInsets.all(12),
                        child: Column(
                          children: [
                            VisualFact(
                              icon: Icons.fingerprint_rounded,
                              label: 'PIN or biometrics',
                            ),
                            VisualFact(
                              icon: Icons.key_rounded,
                              label: 'Restore: backup + key',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class DeviceLockSettings extends StatefulWidget {
  const DeviceLockSettings({super.key, required this.lock});
  final DeviceLock lock;
  @override
  State<DeviceLockSettings> createState() => _DeviceLockSettingsState();
}

class _DeviceLockSettingsState extends State<DeviceLockSettings> {
  final _current = TextEditingController(),
      _new = TextEditingController(),
      _confirm = TextEditingController();
  int _length = 6;
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _action(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      _current.clear();
      _new.clear();
      _confirm.clear();
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e
              .toString()
              .replaceFirst('Bad state: ', '')
              .replaceFirst('Invalid argument(s): ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController controller, String label, int length) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: controller,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: length,
          decoration: InputDecoration(labelText: label),
        ),
      );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.lock,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('App lock')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            widget.lock.enabled ? 'PIN lock is on' : 'Choose a PIN',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 20),
          if (widget.lock.enabled)
            _field(_current, 'Current PIN', widget.lock.pinLength),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 6, label: Text('6 digits')),
              ButtonSegment(value: 4, label: Text('4 digits')),
            ],
            selected: {_length},
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() {
                    _length = s.single;
                    _new.clear();
                    _confirm.clear();
                  }),
          ),
          const SizedBox(height: 16),
          _field(_new, 'New PIN', _length),
          _field(_confirm, 'Confirm PIN', _length),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_busy) const LinearProgressIndicator(),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _action(() async {
                    if (_new.text.length != _length ||
                        _confirm.text != _new.text) {
                      throw StateError('Enter matching $_length-digit PINs.');
                    }
                    await widget.lock.configure(
                      _new.text,
                      currentPin: _current.text,
                    );
                  }),
            child: Text(widget.lock.enabled ? 'Change PIN' : 'Enable PIN'),
          ),
          if (widget.lock.enabled) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use device biometrics'),
              value: widget.lock.biometricEnabled,
              onChanged: _busy
                  ? null
                  : (v) => _action(
                      () => widget.lock.setBiometrics(v, _current.text),
                    ),
            ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _action(() => widget.lock.disable(_current.text)),
              child: const Text('Turn off PIN'),
            ),
            TextButton(
              onPressed: _busy ? null : widget.lock.lock,
              child: const Text('Lock now'),
            ),
          ],
        ],
      ),
    ),
  );
}
