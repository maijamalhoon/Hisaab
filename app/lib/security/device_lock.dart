import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:pointycastle/export.dart';

import 'secure_key_store.dart';

String _derivePin(Map<String, String> input) {
  final kdf = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(base64Decode(input['salt']!), 210000, 32));
  return base64Encode(
    kdf.process(Uint8List.fromList(utf8.encode(input['pin']!))),
  );
}

abstract interface class BiometricAccess {
  Future<bool> available();
  Future<bool> authenticate();
}

class DeviceBiometrics implements BiometricAccess {
  DeviceBiometrics(this.identity);
  final String identity;
  Future<void> prepare() async {
    if (Platform.isAndroid) {
      await _android.invokeMethod<void>('prepare', {'identity': identity});
    }
  }

  final LocalAuthentication _auth = LocalAuthentication();
  static const _android = MethodChannel('app.hisaab/biometrics');
  @override
  Future<bool> available() async {
    if (Platform.isAndroid) {
      return await _android.invokeMethod<bool>('available') ?? false;
    }
    return await _auth.canCheckBiometrics &&
        (await _auth.getAvailableBiometrics()).isNotEmpty;
  }

  @override
  Future<bool> authenticate() async {
    if (Platform.isAndroid) {
      return await _android.invokeMethod<bool>('authenticate', {
            'identity': identity,
          }) ??
          false;
    }
    return _auth.authenticate(
      localizedReason: 'Unlock your Hisaab records',
      biometricOnly: true,
      sensitiveTransaction: true,
      persistAcrossBackgrounding: false,
    );
  }
}

/// Optional app-access gate. Database keys remain OS protected, independent of
/// the PIN; a forgotten PIN never authorizes deleting or recreating a vault key.
class DeviceLock extends ChangeNotifier {
  DeviceLock({
    required this.identity,
    SecureKeyStore? store,
    BiometricAccess? biometrics,
    DateTime Function()? now,
  }) : _store = store ?? const FlutterSecureKeyStore(),
       biometrics = biometrics ?? DeviceBiometrics(identity),
       _now = now ?? DateTime.now;
  final String identity;
  final SecureKeyStore _store;
  final BiometricAccess biometrics;
  final DateTime Function() _now;
  Map<String, dynamic>? _record;
  bool unlocked = false;
  bool _busy = false;
  int _lockEpoch = 0;
  String get _namespace => 'hisaab_app_lock_$identity';
  bool get enabled => _record != null;
  bool get biometricEnabled => _record?['biometrics'] == true;
  bool get locked => enabled && !unlocked;
  int get pinLength => (_record?['length'] as int?) ?? 6;
  int get waitSeconds {
    final until = (_record?['until'] as int?) ?? 0;
    return max(0, ((until - _now().millisecondsSinceEpoch) / 1000).ceil());
  }

  Future<void> load() async {
    final raw = await _store.read(_namespace, 'policy');
    if (raw != null) {
      final r = jsonDecode(raw) as Map<String, dynamic>;
      if (r['version'] != 1 ||
          !{4, 6}.contains(r['length']) ||
          r['salt'] is! String ||
          r['hash'] is! String ||
          r['failures'] is! int ||
          r['until'] is! int) {
        throw StateError(
          'App lock needs device recovery. No records were reset.',
        );
      }
      _record = r;
    }
    unlocked = !enabled;
    notifyListeners();
  }

  Future<void> _save(Map<String, dynamic> record) async {
    final encoded = jsonEncode(record);
    await _store.write(_namespace, 'policy', encoded);
    if (await _store.read(_namespace, 'policy') != encoded) {
      throw StateError('Protected settings could not save.');
    }
    _record = record;
  }

  Future<void> configure(String pin, {String? currentPin}) async {
    final epoch = _lockEpoch;
    if (!RegExp(r'^(?:[0-9]{4}|[0-9]{6})$').hasMatch(pin)) {
      throw ArgumentError('Choose four or six digits.');
    }
    if (enabled && (currentPin == null || !await verifyPin(currentPin))) {
      throw StateError('Current PIN is incorrect.');
    }
    final random = Random.secure();
    final salt = base64Encode(List.generate(32, (_) => random.nextInt(256)));
    final hash = await compute(_derivePin, {'pin': pin, 'salt': salt});
    await _save({
      'version': 1,
      'length': pin.length,
      'salt': salt,
      'hash': hash,
      'failures': 0,
      'until': 0,
      'biometrics': false,
    });
    unlocked = epoch == _lockEpoch;
    notifyListeners();
  }

  Future<bool> verifyPin(String pin) async {
    if (_busy) throw StateError('An unlock is already in progress.');
    if (!enabled) return true;
    if (waitSeconds > 0) throw StateError('Try again in $waitSeconds seconds.');
    _busy = true;
    final epoch = _lockEpoch;
    try {
      // Invalid-length attempts consume the same retry budget.
      final actual = await compute(_derivePin, {
        'pin': pin,
        'salt': _record!['salt'] as String,
      });
      final expected = _record!['hash'] as String;
      var difference = actual.length ^ expected.length;
      for (var i = 0; i < min(actual.length, expected.length); i++) {
        difference |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
      }
      if (difference == 0) {
        await _save({..._record!, 'failures': 0, 'until': 0});
        unlocked = epoch == _lockEpoch;
        notifyListeners();
        return unlocked;
      }
      final failures = (_record!['failures'] as int) + 1;
      final delay = failures < 5 ? 0 : 30 * (1 << min(6, failures - 5));
      await _save({
        ..._record!,
        'failures': failures,
        'until': _now().millisecondsSinceEpoch + delay * 1000,
      });
      notifyListeners();
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<void> setBiometrics(bool value, String pin) async {
    if (!enabled || !await verifyPin(pin)) {
      throw StateError('Current PIN is incorrect.');
    }
    if (value && !await biometrics.available()) {
      throw StateError('No supported biometric is enrolled on this device.');
    }
    if (value && biometrics is DeviceBiometrics) {
      await (biometrics as DeviceBiometrics).prepare();
    }
    if (value && !await biometrics.authenticate()) {
      throw StateError('Biometric setup was cancelled.');
    }
    await _save({..._record!, 'biometrics': value});
    notifyListeners();
  }

  Future<bool> unlockBiometric() async {
    if (!biometricEnabled || waitSeconds > 0 || _busy) return false;
    _busy = true;
    final epoch = _lockEpoch;
    try {
      if (!await biometrics.available() || !await biometrics.authenticate()) {
        return false;
      }
      unlocked = epoch == _lockEpoch;
      notifyListeners();
      return unlocked;
    } finally {
      _busy = false;
    }
  }

  Future<void> disable(String pin) async {
    if (!await verifyPin(pin)) throw StateError('Current PIN is incorrect.');
    await _store.delete(_namespace, 'policy');
    if (await _store.read(_namespace, 'policy') != null) {
      throw StateError('App lock could not be disabled.');
    }
    _record = null;
    unlocked = true;
    notifyListeners();
  }

  void lock({bool cancelPending = true}) {
    if (cancelPending) _lockEpoch++;
    if (enabled) {
      unlocked = false;
      notifyListeners();
    }
  }
}
