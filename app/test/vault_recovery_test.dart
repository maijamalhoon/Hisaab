import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/application/vault_recovery.dart';
import 'package:hisaab/data/portable_backup.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/security/device_lock.dart';
import 'package:hisaab/security/vault_registry.dart';

import 'support/recovery_fixtures.dart';
import 'vault_registry_test.dart' show FaultStore;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDown(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  Future<RecoveryVaultFixture> make({FaultStore? store}) async {
    final f = RecoveryVaultFixture(store: store);
    await f.initialize();
    addTearDown(f.close);
    await f.original.addAccount(
      'Exact bank',
      AccountKind.bank,
      BigInt.parse('9007199254740993'),
      '2026-12-01',
    );
    return f;
  }

  test('encrypted recovery survives close and reopen while old key, policy and pending intent still open the original', () async {
    final folder = await Directory.systemTemp.createTemp(
      'hisaab_recovery_files_',
    );
    final f = RecoveryVaultFixture(directory: folder);
    addTearDown(() async {
      await f.close();
      final root = Directory.systemTemp.absolute.path;
      if (folder.absolute.parent.path != root ||
          !folder.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('hisaab_recovery_files_')) {
        throw StateError('Unsafe synthetic test cleanup path');
      }
      await folder.delete(recursive: true);
    });
    await f.initialize();
    // Use a real verifiable PIN in this disk round trip. Other cases use a
    // fabricated locked policy to avoid repeated expensive PIN derivations.
    await f.store.delete(
      RecoveryVaultFixture.policy(f.original.deviceVaultId),
      'policy',
    );
    f.original.deviceLock = DeviceLock(
      identity: f.original.deviceVaultId,
      store: f.store,
    );
    await f.original.deviceLock!.load();
    await f.original.deviceLock!.configure('123456');
    f.original.deviceLock!.lock();
    final oldKey = await f.store.read(
      'synthetic-db-keys',
      VaultSlot.original(recoveryOwner).keyName,
    );
    final oldPolicy = await f.store.read(
      RecoveryVaultFixture.policy(f.original.deviceVaultId),
      'policy',
    );
    await f.original.addAccount(
      'Encrypted original sentinel',
      AccountKind.bank,
      BigInt.parse('9007199254740993'),
      '2026-12-01',
    );
    final originalOps =
        (await f.original.database
                .select(f.original.database.outboxTable)
                .get())
            .map((r) => r.opId)
            .toSet();
    final key = BackupCipher.newRecoveryKey();
    final encrypted = BackupCipher.seal(
      await f.original.portableBackup.snapshot(),
      key,
    );
    final recovery = f.recovery();
    await recovery.prepareBackup(encrypted, key);
    final recovered = await recovery.commit('654321');
    final newKey = await f.store.read(
      'synthetic-db-keys',
      VaultSlot.parse(recoveryOwner, recovered.deviceVaultId).keyName,
    );
    expect(newKey, isNot(oldKey));
    await recovered.close();
    await f.original.close();
    final reopened = await f.reopenSelected();
    expect(reopened.deviceLock!.locked, isTrue);
    expect(await reopened.deviceLock!.verifyPin('654321'), isTrue);
    expect(
      reopened.state.accounts.values.single.balanceMinor,
      BigInt.parse('9007199254740993'),
    );
    final old = await f.reopenOriginal();
    expect(old.deviceLock!.locked, isTrue);
    expect(await old.deviceLock!.verifyPin('123456'), isTrue);
    expect(
      (await old.database.select(old.database.outboxTable).get())
          .map((r) => r.opId)
          .toSet(),
      originalOps,
    );
    expect(
      await f.store.read(
        'synthetic-db-keys',
        VaultSlot.original(recoveryOwner).keyName,
      ),
      oldKey,
    );
    expect(
      await f.store.read(
        RecoveryVaultFixture.policy(old.deviceVaultId),
        'policy',
      ),
      oldPolicy,
    );
    for (final file in folder.listSync().whereType<File>()) {
      expect(
        String.fromCharCodes(await file.readAsBytes()),
        isNot(contains('Encrypted original sentinel')),
      );
    }
  });

  test('verified deletion during recovery blocks and clears the original before any new copy opens', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final f = await make();
    final auth = RecoveryAuthFixture()..deleted = true;
    await auth.initialize();
    addTearDown(auth.close);
    final recovery = f.recovery();
    await expectLater(
      recovery.prepareOnline(await auth.verify()),
      throwsStateError,
    );
    expect(f.original.accountDeleted, isTrue);
    expect(f.original.state.accounts, isEmpty);
    expect(
      await const FlutterSecureStorage().read(
        key: 'hisaab.revoked.$recoveryOwner',
      ),
      'true',
    );
    expect((await f.registry.read(recoveryOwner)).staged, isEmpty);
    await recovery.cancel();
    expect(f.original.recoverySealed, isTrue);
  });

  test('backup recovery selects a new protected copy and preserves original pending IDs and PIN policy', () async {
    final f = await make();
    final oldPolicy = await f.store.read(
      RecoveryVaultFixture.policy(f.original.deviceVaultId),
      'policy',
    );
    final key = BackupCipher.newRecoveryKey();
    await f.original.database.setPreference('budgetAlerts', 'true');
    final encrypted = BackupCipher.seal(
      await f.original.portableBackup.snapshot(),
      key,
    );
    final savedOps =
        (await f.original.database
                .select(f.original.database.outboxTable)
                .get())
            .map((r) => r.opId)
            .toSet();
    await f.original.record(
      kind: MovementKind.expense,
      accountId: f.original.state.accounts.keys.single,
      categoryId: 'cat_food',
      amount: BigInt.from(123),
      date: '2026-12-02',
    );
    final originalBalance =
        f.original.state.accounts.values.single.balanceMinor;
    final recovery = f.recovery();
    await recovery.prepareBackup(encrypted, key);
    expect(
      (await f.registry.read(recoveryOwner)).active.id,
      f.original.deviceVaultId,
    );
    final copy = recovery.preview!;
    expect(await copy.database.preference('budgetAlerts'), 'false');
    expect(
      copy.state.accounts.values.single.balanceMinor,
      BigInt.parse('9007199254740993'),
    );
    expect(
      (await copy.database.select(copy.database.outboxTable).get())
          .map((r) => r.opId)
          .toSet(),
      savedOps,
    );
    final restored = await recovery.commit('654321');
      await expectLater(recovery.commit('111111'), throwsStateError);
    expect(restored, same(copy));
    expect(restored.deviceLock!.enabled, isTrue);
    restored.deviceLock!.lock();
    expect(await restored.deviceLock!.verifyPin('654321'), isTrue);
    final selected = await f.registry.read(recoveryOwner);
    expect(selected.active.id, copy.deviceVaultId);
    expect(selected.sealed.single.id, f.original.deviceVaultId);
    expect(
      f.original.state.accounts.values.single.balanceMinor,
      originalBalance,
    );
    expect(
      await f.store.read(
        RecoveryVaultFixture.policy(f.original.deviceVaultId),
        'policy',
      ),
      oldPolicy,
    );
    expect(
      (await f.original.database.select(f.original.database.outboxTable).get()),
      hasLength(2),
    );
    expect(f.original.deviceLock!.locked, isTrue);
  });

  test('cancel and invalid backup keys leave original records and selection intact', () async {
    final f = await make();
    final recovery = f.recovery();
    final key = BackupCipher.newRecoveryKey();
    final encrypted = BackupCipher.seal(
      await f.original.portableBackup.snapshot(),
      key,
    );
    await expectLater(
      recovery.prepareBackup(encrypted, BackupCipher.newRecoveryKey()),
      throwsA(isA<BackupProblem>()),
    );
    expect((await f.registry.read(recoveryOwner)).staged, isEmpty);
    await recovery.prepareBackup(encrypted, key);
    await recovery.cancel();
    expect(
      (await f.registry.read(recoveryOwner)).active.id,
      f.original.deviceVaultId,
    );
    expect((await f.registry.read(recoveryOwner)).staged, hasLength(1));
    expect(f.original.recoverySealed, isFalse);
    expect(f.original.deviceLock!.locked, isTrue);
    expect(
      f.original.state.accounts.values.single.balanceMinor,
      BigInt.parse('9007199254740993'),
    );
  });

  test('online recovery takes only accepted authority state, with exact cursor and original operation IDs', () async {
    final f = await make();
    final auth = RecoveryAuthFixture();
    auth.wire = LedgerCodec.encode(f.original.state);
    await auth.initialize();
    addTearDown(auth.close);
    final originalOps = await f.original.database
        .select(f.original.database.outboxTable)
        .get();
    final permit = await auth.verify();
    final recovery = f.recovery();
    await recovery.prepareOnline(permit);
    final copy = recovery.preview!;
    expect(
      copy.state.entries.map((e) => e.opId),
      f.original.state.entries.map((e) => e.opId),
    );
    expect(
      copy.state.entries.every((e) => e.syncStatus == SyncItemStatus.accepted),
      isTrue,
    );
    expect(
      await copy.database.select(copy.database.outboxTable).get(),
      isEmpty,
    );
    final meta = await copy.database
        .select(copy.database.vaultMetaTable)
        .getSingle();
    expect(meta.lastCursor, BigInt.parse(auth.cursor));
    expect(meta.restoreEpoch, 7);
    await recovery.commit('654321');
    expect(auth.refreshes, 1);
    expect(auth.pulls, hasLength(2));
    expect(auth.pulls.last['after'], auth.cursor);
    expect(
      (await f.original.database.select(f.original.database.outboxTable).get())
          .map((r) => r.opId),
      originalOps.map((r) => r.opId),
    );
    expect(
      () => permit.check(recoveryOwner, f.original.deviceVaultId),
      throwsStateError,
    );
  });

  test('wrong owner and malformed online records cannot select or replace any vault', () async {
    final f = await make();
    final auth = RecoveryAuthFixture()..responseOwner = recoveryOther;
    await auth.initialize();
    addTearDown(auth.close);
    final recovery = f.recovery();
    await expectLater(
      recovery.prepareOnline(await auth.verify()),
      throwsStateError,
    );
    expect((await f.registry.read(recoveryOwner)).staged, isEmpty);
    auth.responseOwner = recoveryOwner;
    auth.wire['accounts'] = [
      {'id': 'broken'},
    ];
    await expectLater(
      recovery.prepareOnline(await auth.verify()),
      throwsA(isA<TypeError>()),
    );
    expect(
      (await f.registry.read(recoveryOwner)).active.id,
      f.original.deviceVaultId,
    );
    expect(f.original.state.accounts, hasLength(1));
    await recovery.cancel();
  });

  test('changed online head refuses publication and keeps all unsynced original intent', () async {
    final f = await make();
    final auth = RecoveryAuthFixture();
    await auth.initialize();
    addTearDown(auth.close);
    final recovery = f.recovery();
    await recovery.prepareOnline(await auth.verify());
    auth.cursor = '9007199254740994';
    await expectLater(recovery.commit('654321'), throwsStateError);
    expect(
      (await f.registry.read(recoveryOwner)).active.id,
      f.original.deviceVaultId,
    );
    expect(f.original.state.accounts, hasLength(1));
    expect(
      await f.original.database.select(f.original.database.outboxTable).get(),
      hasLength(1),
    );
    await recovery.cancel();
  });

  test('background invalidation cannot bypass a fresh proof or new PIN', () async {
    final f = await make();
    final auth = RecoveryAuthFixture();
    await auth.initialize();
    addTearDown(auth.close);
    final recovery = f.recovery();
    await recovery.prepareOnline(await auth.verify());
    recovery.invalidateIdentity();
    await expectLater(recovery.commit('654321'), throwsStateError);
    expect(
      (await f.registry.read(recoveryOwner)).active.id,
      f.original.deviceVaultId,
    );
    await recovery.cancel();
  });

  test('ambiguous pointer readback preserves a PIN-protected candidate and never resumes old writes', () async {
    final store = FaultStore();
    final f = await make(store: store);
    final key = BackupCipher.newRecoveryKey();
    final encrypted = BackupCipher.seal(
      await f.original.portableBackup.snapshot(),
      key,
    );
    final recovery = f.recovery();
    await recovery.prepareBackup(encrypted, key);
    final candidate = recovery.preview!;
    store.failNamespace = 'hisaab_vault_selection_v1';
    store.failReadAfterWrite = true;
    await expectLater(
      recovery.commit('654321'),
      throwsA(isA<RecoveryPublicationUnknown>()),
    );
    expect(
      (await f.registry.read(recoveryOwner)).active.id,
      candidate.deviceVaultId,
    );
    expect(candidate.deviceLock!.enabled, isTrue);
    expect(f.original.deviceLock!.locked, isTrue);
    // No service rollback or key deletion occurs on an ambiguous publication.
    expect(store.deletes, 0);
    expect(recovery.requiresReopen, isTrue);
    await recovery.cancel();
    expect(f.original.recoverySealed, isTrue);
  });
}
