import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/security/secure_key_store.dart';
import 'package:hisaab/security/vault_registry.dart';

const owner = '11111111-1111-4111-8111-111111111111';
const other = '22222222-2222-4222-8222-222222222222';
const namespace = 'hisaab_vault_selection_v1';

class FaultStore extends InMemoryKeyStore {
  bool failReadAfterWrite = false;
  String? failNamespace;
  bool _failRead = false;
  int deletes = 0;
  @override
  Future<void> write(String namespace, String key, String value) async {
    await super.write(namespace, key, value);
    if (failReadAfterWrite &&
        (failNamespace == null || failNamespace == namespace)) {
      failReadAfterWrite = false;
      _failRead = true;
    }
  }

  @override
  Future<String?> read(String namespace, String key) async {
    if (_failRead) {
      _failRead = false;
      throw StateError('synthetic protected read failure');
    }
    return super.read(namespace, key);
  }

  @override
  Future<void> delete(String namespace, String key) async {
    deletes++;
    await super.delete(namespace, key);
  }
}

void main() {
  test('original installed vault paths and key names stay compatible', () {
    final local = VaultSlot.original('local-device-profile');
    expect(local.id, 'alpha-local-v1');
    expect(local.keyName, 'hisaab.alpha.v1.database-key');
    final user = VaultSlot.original(owner);
    expect(user.id, 'user-$owner-v1');
    expect(user.keyName, 'hisaab.user.$owner.v1.database-key');
    for (final id in [
      '../secret',
      'user-$other-v1',
      'user-$owner-recovery-x-v1',
    ]) {
      expect(() => VaultSlot.parse(owner, id), throwsStateError);
    }
  });

  test('stage keeps original selected; publish retains originals and other candidates', () async {
    final store = FaultStore();
    final registry = VaultRegistry(store: store);
    final original = VaultSlot.original(owner);
    final first = VaultSlot.recovery(owner, 'a' * 32);
    final second = VaultSlot.recovery(owner, 'b' * 32);
    await registry.register(original: original, candidate: first);
    await registry.register(original: original, candidate: second);
    expect((await registry.read(owner)).active.id, original.id);
    await registry.publish(original: original, candidate: first);
    final reopened = await VaultRegistry(store: store).read(owner);
    expect(reopened.active.id, first.id);
    expect(reopened.sealed.single.id, original.id);
    expect(reopened.staged.single.id, second.id);
    expect(store.deletes, 0);
  });

  test('concurrent publication permits one winner and retains every file reference', () async {
    final registry = VaultRegistry(store: FaultStore());
    final original = VaultSlot.original(owner);
    final candidates = [
      VaultSlot.recovery(owner, 'a' * 32),
      VaultSlot.recovery(owner, 'b' * 32),
    ];
    for (final candidate in candidates) {
      await registry.register(original: original, candidate: candidate);
    }
    final results = await Future.wait([
      for (final candidate in candidates)
        registry
            .publish(original: original, candidate: candidate)
            .then((_) => true, onError: (Object _) => false),
    ]);
    expect(results.where((passed) => passed), hasLength(1));
    expect((await registry.read(owner)).all.map((s) => s.id).toSet(), {
      original.id,
      ...candidates.map((s) => s.id),
    });
  });

  test(
    'ambiguous publication readback never removes the candidate or original',
    () async {
      final store = FaultStore();
      final registry = VaultRegistry(store: store);
      final original = VaultSlot.original(owner);
      final candidate = VaultSlot.recovery(owner, 'a' * 32);
      await registry.register(original: original, candidate: candidate);
      store.failReadAfterWrite = true;
      await expectLater(
        registry.publish(original: original, candidate: candidate),
        throwsStateError,
      );
      final restarted = await registry.read(owner);
      expect(restarted.active.id, candidate.id);
      expect(restarted.sealed.single.id, original.id);
      expect(store.deletes, 0);
    },
  );

  test('missing registration and a different owner cannot publish', () async {
    final registry = VaultRegistry(store: FaultStore());
    final original = VaultSlot.original(owner);
    await expectLater(
      registry.publish(
        original: original,
        candidate: VaultSlot.recovery(owner, 'a' * 32),
      ),
      throwsStateError,
    );
    await expectLater(
      registry.register(
        original: original,
        candidate: VaultSlot.recovery(other, 'a' * 32),
      ),
      throwsStateError,
    );
    expect((await registry.read(owner)).active.id, original.id);
  });

  test('corrupt, cross-owner and duplicate selections fail closed', () async {
    final store = FaultStore();
    final registry = VaultRegistry(store: store);
    for (final raw in [
      '{',
      jsonEncode({
        'version': 1,
        'owner': other,
        'active': VaultSlot.original(other).id,
        'sealed': [],
        'staged': [],
      }),
      jsonEncode({
        'version': 1,
        'owner': owner,
        'active': VaultSlot.original(owner).id,
        'sealed': [VaultSlot.original(owner).id],
        'staged': [],
      }),
    ]) {
      await store.write(namespace, owner, raw);
      await expectLater(registry.read(owner), throwsStateError);
    }
    expect(store.deletes, 0);
  });
}
