import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/security/device_lock.dart';
import 'package:hisaab/security/secure_key_store.dart';

class Bio implements BiometricAccess {
  bool supported = true, success = true;
  Completer<bool>? pending;
  @override
  Future<bool> available() async => supported;
  @override
  Future<bool> authenticate() async =>
      pending == null ? success : await pending!.future;
}

void main() {
  test('four/six digit PIN, persisted retry limits, restart lock and protected recovery', () async {
    final store = InMemoryKeyStore(), bio = Bio();
    var now = DateTime.utc(2026, 12, 2);
    final lock = DeviceLock(
      identity: 'a',
      store: store,
      biometrics: bio,
      now: () => now,
    );
    await lock.load();
    expect(lock.enabled, false);
    await expectLater(lock.configure('12345'), throwsArgumentError);
    await lock.configure('654321');
    lock.lock();
    expect(lock.locked, true);
    expect(await lock.verifyPin('654321'), true);
    await lock.setBiometrics(true, '654321');
    lock.lock();
    bio.success = false;
    expect(await lock.unlockBiometric(), false);
    expect(lock.locked, true);
    bio.success = true;
    expect(await lock.unlockBiometric(), true);
    lock.lock();
    for (var i = 0; i < 5; i++) {
      expect(await lock.verifyPin('000000'), false);
    }
    expect(lock.waitSeconds, 30);
    final reopened = DeviceLock(
      identity: 'a',
      store: store,
      biometrics: bio,
      now: () => now,
    );
    await reopened.load();
    expect(reopened.locked, true);
    expect(reopened.waitSeconds, 30);
    await expectLater(reopened.verifyPin('654321'), throwsStateError);
    expect(await reopened.unlockBiometric(), false);
    now = now.add(const Duration(seconds: 31));
    expect(await reopened.verifyPin('654321'), true);
    await reopened.configure('1234', currentPin: '654321');
    expect(reopened.pinLength, 4);
    expect(reopened.biometricEnabled, false);
    await expectLater(reopened.disable('9999'), throwsStateError);
    expect(reopened.enabled, true);
    await reopened.disable('1234');
    expect(reopened.enabled, false);
  });
  test('device and identity lock namespaces are isolated', () async {
    final store = InMemoryKeyStore();
    final a = DeviceLock(identity: 'a', store: store, biometrics: Bio());
    await a.load();
    await a.configure('123456');
    final b = DeviceLock(identity: 'b', store: store, biometrics: Bio());
    await b.load();
    expect(b.enabled, false);
  });
  test(
    'background locking invalidates in-flight PIN and biometric results',
    () async {
      final bio = Bio();
      final lock = DeviceLock(
        identity: 'race',
        store: InMemoryKeyStore(),
        biometrics: bio,
      );
      await lock.load();
      await lock.configure('654321');
      await lock.setBiometrics(true, '654321');
      lock.lock();
      final pendingPin = lock.verifyPin('654321');
      lock.lock();
      expect(await pendingPin, false);
      expect(lock.locked, true);
      bio.pending = Completer<bool>();
      final pendingBiometric = lock.unlockBiometric();
      await Future<void>.delayed(Duration.zero);
      lock.lock();
      bio.pending!.complete(true);
      expect(await pendingBiometric, false);
      expect(lock.locked, true);
      bio.pending = null;
      final foregroundBiometric = lock.unlockBiometric();
      lock.lock(cancelPending: false);
      expect(await foregroundBiometric, true);
    },
  );
}
