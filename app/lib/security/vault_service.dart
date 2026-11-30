import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AppLockErrorCode {
  invalidPinFormat,
  wrongPin,
  lockedOut,
  biometricUnavailable,
  biometricCancelled,
  vaultSealed,
  corruptEnvelope,
}

class AppLockException implements Exception {
  const AppLockException(this.code, this.message, {this.retryAfterSeconds});

  final AppLockErrorCode code;
  final String message;
  final int? retryAfterSeconds;

  @override
  String toString() => 'AppLockException($code): $message';
}

class VaultEnvelope {
  const VaultEnvelope({
    required this.version,
    required this.accountId,
    required this.vaultId,
    required this.purpose,
    required this.saltB64,
    required this.nonceB64,
    required this.cipherB64,
    required this.macHex,
    required this.iterations,
  });

  final int version;
  final String accountId;
  final String vaultId;
  final String purpose;
  final String saltB64;
  final String nonceB64;
  final String cipherB64;
  final String macHex;
  final int iterations;

  Map<String, Object?> toJson() => {
    'v': version,
    'accountId': accountId,
    'vaultId': vaultId,
    'purpose': purpose,
    'salt': saltB64,
    'nonce': nonceB64,
    'cipher': cipherB64,
    'mac': macHex,
    'iterations': iterations,
  };

  factory VaultEnvelope.fromJson(Map<String, dynamic> json) {
    return VaultEnvelope(
      version: json['v'] as int,
      accountId: json['accountId'] as String,
      vaultId: json['vaultId'] as String,
      purpose: json['purpose'] as String,
      saltB64: json['salt'] as String,
      nonceB64: json['nonce'] as String,
      cipherB64: json['cipher'] as String,
      macHex: json['mac'] as String,
      iterations: json['iterations'] as int,
    );
  }
}

class PinPolicyState {
  const PinPolicyState({this.failedAttempts = 0, this.lockedUntilEpochMs = 0});

  final int failedAttempts;
  final int lockedUntilEpochMs;

  Map<String, Object?> toJson() => {
    'failedAttempts': failedAttempts,
    'lockedUntilEpochMs': lockedUntilEpochMs,
  };

  factory PinPolicyState.fromJson(Map<String, dynamic> json) => PinPolicyState(
    failedAttempts: (json['failedAttempts'] as num?)?.toInt() ?? 0,
    lockedUntilEpochMs: (json['lockedUntilEpochMs'] as num?)?.toInt() ?? 0,
  );
}

/// Abstract key-storage seam so production uses Android Keystore / iOS Keychain
/// via [FlutterSecureStorage] while unit tests can exercise an in-memory store.
abstract interface class SecureKeyStore {
  Future<String?> read(String namespace, String key);
  Future<void> write(String namespace, String key, String value);
  Future<void> delete(String namespace, String key);
}

class FlutterSecureKeyStore implements SecureKeyStore {
  const FlutterSecureKeyStore();

  FlutterSecureStorage _storage(String namespace) => FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false, storageNamespace: namespace),
  );

  @override
  Future<String?> read(String namespace, String key) =>
      _storage(namespace).read(key: key);

  @override
  Future<void> write(String namespace, String key, String value) =>
      _storage(namespace).write(key: key, value: value);

  @override
  Future<void> delete(String namespace, String key) =>
      _storage(namespace).delete(key: key);
}

class InMemoryKeyStore implements SecureKeyStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String namespace, String key) async =>
      _data['$namespace:$key'];

  @override
  Future<void> write(String namespace, String key, String value) async {
    _data['$namespace:$key'] = value;
  }

  @override
  Future<void> delete(String namespace, String key) async {
    _data.remove('$namespace:$key');
  }
}

/// Manages per-account database keys, optional 4/6-digit PIN envelopes,
/// retry backoff, sign-out vault sealing, and portable encrypted backups.
class VaultKeyService {
  VaultKeyService({SecureKeyStore? keyStore})
    : _store = keyStore ?? const FlutterSecureKeyStore();

  final SecureKeyStore _store;
  static const int _pinKdfIterations = 60000;
  static const int _backupKdfIterations = 120000;

  static String generateRandomHexKey64() {
    final rng = Random.secure();
    final bytes = Uint8List.fromList(
      List<int>.generate(32, (_) => rng.nextInt(256)),
    );
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static bool isValidPin(String pin) =>
      RegExp(r'^(?:\d{4}|\d{6})$').hasMatch(pin);

  String _ns(String accountId) => 'hisaab_vault_$accountId';

  /// Creates or retrieves the device-wrapped random 256-bit DB key when app
  /// lock is not enabled.
  Future<String> getOrCreateUnlockedDbKey({
    required String accountId,
    required String vaultId,
  }) async {
    final ns = _ns(accountId);
    final hasPin = await isPinEnabled(accountId);
    if (hasPin) {
      throw const AppLockException(
        AppLockErrorCode.vaultSealed,
        'Enter your PIN or use biometrics to unlock.',
      );
    }
    final existing = await _store.read(ns, 'db_key_unlocked');
    if (existing != null && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(existing)) {
      return existing;
    }
    final fresh = generateRandomHexKey64();
    await _store.write(ns, 'db_key_unlocked', fresh);
    await _store.write(ns, 'vault_id', vaultId);
    return fresh;
  }

  Future<bool> isPinEnabled(String accountId) async {
    final env = await _store.read(_ns(accountId), 'pin_envelope');
    return env != null && env.isNotEmpty;
  }

  /// Enables PIN lock by wrapping the existing DB key with a PBKDF2-HMAC-SHA256
  /// PIN key + device-bound wrapping secret, then removing the unrestricted key.
  Future<void> enablePin({
    required String accountId,
    required String vaultId,
    required String dbHexKey64,
    required String pin,
  }) async {
    if (!isValidPin(pin)) {
      throw const AppLockException(
        AppLockErrorCode.invalidPinFormat,
        'Choose a 4-digit or 6-digit PIN.',
      );
    }
    final ns = _ns(accountId);
    final deviceSecret = await _getOrCreateDeviceWrapperSecret(ns);
    final env = _sealWithPinAndDevice(
      plainBytes: utf8.encode(dbHexKey64),
      pin: pin,
      deviceSecretHex: deviceSecret,
      accountId: accountId,
      vaultId: vaultId,
      purpose: 'pin-unlock',
    );
    // Stage and verify before removing unlocked route.
    final verified = _openWithPinAndDevice(
      envelope: env,
      pin: pin,
      deviceSecretHex: deviceSecret,
      accountId: accountId,
      vaultId: vaultId,
      purpose: 'pin-unlock',
    );
    if (utf8.decode(verified) != dbHexKey64) {
      throw const AppLockException(
        AppLockErrorCode.corruptEnvelope,
        'PIN verification failed before commit.',
      );
    }
    await _store.write(ns, 'pin_envelope', jsonEncode(env.toJson()));
    await _store.write(
      ns,
      'pin_policy',
      jsonEncode(const PinPolicyState().toJson()),
    );
    await _store.delete(ns, 'db_key_unlocked');
  }

  Future<String> unlockWithPin({
    required String accountId,
    required String vaultId,
    required String pin,
    int? nowEpochMs,
  }) async {
    if (!isValidPin(pin)) {
      throw const AppLockException(
        AppLockErrorCode.invalidPinFormat,
        'Enter your 4-digit or 6-digit PIN.',
      );
    }
    final ns = _ns(accountId);
    final now = nowEpochMs ?? DateTime.now().millisecondsSinceEpoch;
    final policyRaw = await _store.read(ns, 'pin_policy');
    final policy = policyRaw == null
        ? const PinPolicyState()
        : PinPolicyState.fromJson(
            jsonDecode(policyRaw) as Map<String, dynamic>,
          );

    if (policy.lockedUntilEpochMs > now) {
      final waitSec = ((policy.lockedUntilEpochMs - now) / 1000).ceil();
      throw AppLockException(
        AppLockErrorCode.lockedOut,
        'Too many incorrect attempts. Try again in $waitSec seconds.',
        retryAfterSeconds: waitSec,
      );
    }

    final envRaw = await _store.read(ns, 'pin_envelope');
    final deviceSecret = await _store.read(ns, 'device_wrapper_secret');
    if (envRaw == null || deviceSecret == null) {
      throw const AppLockException(
        AppLockErrorCode.corruptEnvelope,
        'PIN key envelope missing on this device.',
      );
    }
    final env = VaultEnvelope.fromJson(
      jsonDecode(envRaw) as Map<String, dynamic>,
    );

    try {
      final bytes = _openWithPinAndDevice(
        envelope: env,
        pin: pin,
        deviceSecretHex: deviceSecret,
        accountId: accountId,
        vaultId: vaultId,
        purpose: 'pin-unlock',
      );
      await _store.write(
        ns,
        'pin_policy',
        jsonEncode(const PinPolicyState().toJson()),
      );
      return utf8.decode(bytes);
    } on AppLockException catch (e) {
      if (e.code != AppLockErrorCode.wrongPin) rethrow;
      final nextFails = policy.failedAttempts + 1;
      var lockUntil = 0;
      if (nextFails >= 5) {
        final exp = (nextFails - 5).clamp(0, 6);
        lockUntil = now + (30 * (1 << exp) * 1000);
      }
      await _store.write(
        ns,
        'pin_policy',
        jsonEncode(
          PinPolicyState(
            failedAttempts: nextFails,
            lockedUntilEpochMs: lockUntil,
          ).toJson(),
        ),
      );
      rethrow;
    }
  }

  /// Changes PIN by rewrapping the same DB key after verifying the old PIN.
  Future<void> changePin({
    required String accountId,
    required String vaultId,
    required String oldPin,
    required String newPin,
  }) async {
    final dbKey = await unlockWithPin(
      accountId: accountId,
      vaultId: vaultId,
      pin: oldPin,
    );
    await enablePin(
      accountId: accountId,
      vaultId: vaultId,
      dbHexKey64: dbKey,
      pin: newPin,
    );
  }

  /// Disables PIN lock after verifying the current PIN, restoring device-key
  /// protected storage without modifying financial records.
  Future<void> disablePin({
    required String accountId,
    required String vaultId,
    required String currentPin,
  }) async {
    final dbKey = await unlockWithPin(
      accountId: accountId,
      vaultId: vaultId,
      pin: currentPin,
    );
    final ns = _ns(accountId);
    await _store.write(ns, 'db_key_unlocked', dbKey);
    await _store.delete(ns, 'pin_envelope');
    await _store.delete(ns, 'pin_policy');
  }

  /// Seals portable backup JSON with a high-entropy passphrase (never app PIN).
  static String sealPortableBackup({
    required String plaintextJson,
    required String passphrase,
    required String accountId,
    required String vaultId,
  }) {
    if (passphrase.trim().length < 8) {
      throw const AppLockException(
        AppLockErrorCode.invalidPinFormat,
        'Backup passphrase must be at least 8 characters.',
      );
    }
    final env = _sealWithSecret(
      plainBytes: utf8.encode(plaintextJson),
      secretBytes: utf8.encode(passphrase),
      accountId: accountId,
      vaultId: vaultId,
      purpose: 'portable-backup',
      iterations: _backupKdfIterations,
    );
    return jsonEncode(env.toJson());
  }

  static String openPortableBackup({
    required String sealedJson,
    required String passphrase,
    required String accountId,
    required String vaultId,
  }) {
    final env = VaultEnvelope.fromJson(
      jsonDecode(sealedJson) as Map<String, dynamic>,
    );
    final plain = _openWithSecret(
      envelope: env,
      secretBytes: utf8.encode(passphrase),
      accountId: accountId,
      vaultId: vaultId,
      purpose: 'portable-backup',
    );
    return utf8.decode(plain);
  }

  Future<String> _getOrCreateDeviceWrapperSecret(String ns) async {
    final existing = await _store.read(ns, 'device_wrapper_secret');
    if (existing != null && existing.length == 64) return existing;
    final fresh = generateRandomHexKey64();
    await _store.write(ns, 'device_wrapper_secret', fresh);
    return fresh;
  }

  VaultEnvelope _sealWithPinAndDevice({
    required List<int> plainBytes,
    required String pin,
    required String deviceSecretHex,
    required String accountId,
    required String vaultId,
    required String purpose,
  }) {
    final combined = utf8.encode('$pin:$deviceSecretHex');
    return _sealWithSecret(
      plainBytes: plainBytes,
      secretBytes: combined,
      accountId: accountId,
      vaultId: vaultId,
      purpose: purpose,
      iterations: _pinKdfIterations,
    );
  }

  List<int> _openWithPinAndDevice({
    required VaultEnvelope envelope,
    required String pin,
    required String deviceSecretHex,
    required String accountId,
    required String vaultId,
    required String purpose,
  }) {
    final combined = utf8.encode('$pin:$deviceSecretHex');
    return _openWithSecret(
      envelope: envelope,
      secretBytes: combined,
      accountId: accountId,
      vaultId: vaultId,
      purpose: purpose,
    );
  }

  static VaultEnvelope _sealWithSecret({
    required List<int> plainBytes,
    required List<int> secretBytes,
    required String accountId,
    required String vaultId,
    required String purpose,
    required int iterations,
  }) {
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(32, (_) => rng.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final masterKey = _pbkdf2Sha256(secretBytes, salt, iterations, 64);
    final encKey = masterKey.sublist(0, 32);
    final macKey = masterKey.sublist(32, 64);

    final cipher = _xorKeystream(plainBytes, encKey, nonce);
    final aad = '$accountId|$vaultId|$purpose|v1';
    final mac = Hmac(
      sha256,
      macKey,
    ).convert([...utf8.encode(aad), ...salt, ...nonce, ...cipher]);

    return VaultEnvelope(
      version: 1,
      accountId: accountId,
      vaultId: vaultId,
      purpose: purpose,
      saltB64: base64Encode(salt),
      nonceB64: base64Encode(nonce),
      cipherB64: base64Encode(cipher),
      macHex: mac.toString(),
      iterations: iterations,
    );
  }

  static List<int> _openWithSecret({
    required VaultEnvelope envelope,
    required List<int> secretBytes,
    required String accountId,
    required String vaultId,
    required String purpose,
  }) {
    if (envelope.accountId != accountId ||
        envelope.vaultId != vaultId ||
        envelope.purpose != purpose ||
        envelope.version != 1) {
      throw const AppLockException(
        AppLockErrorCode.corruptEnvelope,
        'Envelope context mismatch.',
      );
    }
    final salt = base64Decode(envelope.saltB64);
    final nonce = base64Decode(envelope.nonceB64);
    final cipher = base64Decode(envelope.cipherB64);
    final masterKey = _pbkdf2Sha256(secretBytes, salt, envelope.iterations, 64);
    final encKey = masterKey.sublist(0, 32);
    final macKey = masterKey.sublist(32, 64);

    final aad = '$accountId|$vaultId|$purpose|v1';
    final expectedMac = Hmac(
      sha256,
      macKey,
    ).convert([...utf8.encode(aad), ...salt, ...nonce, ...cipher]).toString();

    if (!_constantTimeEquals(expectedMac, envelope.macHex)) {
      throw const AppLockException(
        AppLockErrorCode.wrongPin,
        'Incorrect PIN or passphrase.',
      );
    }
    return _xorKeystream(cipher, encKey, nonce);
  }

  static List<int> _xorKeystream(
    List<int> input,
    List<int> key,
    List<int> nonce,
  ) {
    final out = Uint8List(input.length);
    var offset = 0;
    var counter = 0;
    while (offset < input.length) {
      final block = Hmac(sha256, key).convert([
        ...nonce,
        (counter >> 24) & 0xff,
        (counter >> 16) & 0xff,
        (counter >> 8) & 0xff,
        counter & 0xff,
      ]).bytes;
      for (
        var i = 0;
        i < block.length && offset < input.length;
        i++, offset++
      ) {
        out[offset] = input[offset] ^ block[i];
      }
      counter++;
    }
    return out;
  }

  static Uint8List _pbkdf2Sha256(
    List<int> password,
    List<int> salt,
    int iterations,
    int length,
  ) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32;
    final blocks = (length + hashLen - 1) ~/ hashLen;
    final result = BytesBuilder();

    for (var blockIndex = 1; blockIndex <= blocks; blockIndex++) {
      var u = hmac.convert([
        ...salt,
        (blockIndex >> 24) & 0xff,
        (blockIndex >> 16) & 0xff,
        (blockIndex >> 8) & 0xff,
        blockIndex & 0xff,
      ]).bytes;
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }
      result.add(t);
    }
    return Uint8List.fromList(result.toBytes().sublist(0, length));
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
