import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/data/portable_backup.dart';
import 'package:hisaab/domain/models.dart';

void main() {
  test('AES-GCM opens an independently generated Node crypto fixture', () {
    const key = 'HISAAB1-BwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwc=';
    final envelope = jsonEncode({
      'format': 'hisaab-backup',
      'version': 1,
      'cipher': 'AES-256-GCM',
      'nonce': 'AwMDAwMDAwMDAwMD',
      'data': 'bJDHZipNMCYfLjd8mC6ReIVZlIbXtfIZV6ryw4btTwn/fo9jRSX815clfmzN',
    });
    expect(BackupCipher.open(envelope, key), 'Independent synthetic fixture');
  });
  test(
    'authenticated backup rejects incorrect keys, changes and short PINs',
    () {
      final key = BackupCipher.newRecoveryKey();
      const plain =
          '{"synthetic":"private sentinel","minor":"9007199254740993"}';
      final sealed = BackupCipher.seal(plain, key);
      expect(sealed, isNot(contains('private sentinel')));
      expect(BackupCipher.open(sealed, key), plain);
      expect(BackupCipher.seal(plain, key), isNot(sealed));
      expect(
        () => BackupCipher.open(sealed, BackupCipher.newRecoveryKey()),
        throwsA(isA<BackupProblem>()),
      );
      expect(
        () => BackupCipher.seal(plain, '123456'),
        throwsA(isA<BackupProblem>()),
      );
      final d = jsonDecode(sealed) as Map<String, dynamic>;
      final bytes = base64Decode(d['data'] as String)..[0] ^= 1;
      d['data'] = base64Encode(bytes);
      expect(
        () => BackupCipher.open(jsonEncode(d), key),
        throwsA(isA<BackupProblem>()),
      );
    },
  );
  test('restore retains exact large balances, obligations, budgets and original operation IDs', () async {
    final warning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warning,
    );
    final source = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    final target = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await source.close();
      source.dispose();
      await target.close();
      target.dispose();
    });
    final date = FinanceController.today();
    await source.addAccount(
      'Exact bank',
      AccountKind.bank,
      BigInt.parse('9007199254740993'),
      date,
    );
    final bank = source.state.accounts.keys.single;
    final person = await source.addPerson('Synthetic person', 'Friend');
    await source.record(
      kind: MovementKind.lend,
      accountId: bank,
      personId: person,
      amount: BigInt.from(20000),
      date: date,
      operationId: 'loan',
    );
    await source.record(
      kind: MovementKind.receive,
      accountId: bank,
      personId: person,
      amount: BigInt.from(5000),
      date: date,
      operationId: 'receipt',
    );
    await source.addBill(
      operationId: 'bill',
      title: 'Test bill',
      amount: BigInt.from(10000),
      date: date,
      categoryId: 'cat_food',
    );
    await source.payBill(
      operationId: 'paid',
      billId: 'bill_bill',
      accountId: bank,
      amount: BigInt.from(2500),
      date: date,
    );
    await source.setBudget(
      operationId: 'budget',
      categoryId: 'cat_food',
      month: date.substring(0, 7),
      limit: BigInt.from(10000),
      futureMonths: true,
    );
    final from = PortableBackup(
      source.database,
      vaultId: source.activeVaultId,
      ownerId: source.activeOwnerId,
    );
    final into = PortableBackup(
      target.database,
      vaultId: target.activeVaultId,
      ownerId: target.activeOwnerId,
    );
    final plaintext = await from.snapshot();
    final key = BackupCipher.newRecoveryKey();
    final preview = await into.preview(
      BackupCipher.open(BackupCipher.seal(plaintext, key), key),
    );
    final restored = await into.restore(preview);
    expect(
      restored.accounts[bank]!.balanceMinor,
      source.state.accounts[bank]!.balanceMinor,
    );
    expect(restored.obligations['ob_loan']!.remainingMinor, BigInt.from(15000));
    expect(
      restored.obligations['bill_bill']!.remainingMinor,
      BigInt.from(7500),
    );
    expect(
      restored.categorySpentForMonth('cat_food', date.substring(0, 7)),
      BigInt.from(2500),
    );
    expect(
      restored.effectiveBudgetLimitForMonth('cat_food', date.substring(0, 7)),
      BigInt.from(10000),
    );
    final ids =
        (await source.database.select(source.database.outboxTable).get())
            .map((r) => r.opId)
            .toSet();
    expect(
      (await target.database.select(target.database.outboxTable).get())
          .map((r) => r.opId)
          .toSet(),
      ids,
    );
    expect((await into.preview(plaintext)).alreadyPresent, true);
    await expectLater(into.restore(preview), throwsA(isA<BackupProblem>()));
    await expectLater(
      PortableBackup(
        target.database,
        vaultId: 'other',
        ownerId: 'other',
      ).preview(plaintext),
      throwsA(isA<BackupProblem>()),
    );
  });
  test(
    'changed/invalid imports and occupied targets preserve current records',
    () async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      final backup = PortableBackup(
        c.database,
        vaultId: c.activeVaultId,
        ownerId: c.activeOwnerId,
      );
      final empty = await backup.snapshot();
      final review = await backup.preview(empty);
      review.document['tables']['accounts_table'].add({
        'unexpected': 'bad row',
      });
      await expectLater(backup.restore(review), throwsA(isA<BackupProblem>()));
      expect(
        await c.database.select(c.database.categoriesTable).get(),
        hasLength(2),
      );
      final fresh = await backup.preview(empty);
      await c.addAccount(
        'Keep me',
        AccountKind.cash,
        BigInt.from(12345),
        FinanceController.today(),
      );
      await expectLater(backup.restore(fresh), throwsA(isA<BackupProblem>()));
      expect(
        (await c.database.loadLedgerState(vaultId: c.activeVaultId))
            .accounts
            .values
            .single
            .balanceMinor,
        BigInt.from(12345),
      );
    },
  );
  test(
    'readable export escapes names and retains exact decimal amounts',
    () async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      await c.addAccount(
        '<script>alert(1)</script> & bank',
        AccountKind.bank,
        BigInt.parse('9007199254740993'),
        FinanceController.today(),
      );
      final report = await c.portableBackup.readableReport();
      expect(report, contains('90071992547409.93'));
      expect(
        report,
        contains('&lt;script&gt;alert(1)&lt;&#47;script&gt; &amp; bank'),
      );
      expect(report, isNot(contains('<script>')));
      expect(report, contains('unencrypted'));
      expect(report, contains('Complete history'));
    },
  );
  test('changed operation hashes and duplicate rows cannot replace even empty-space preferences', () async {
    final prior = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = prior,
    );
    final source = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    final target = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await source.close();
      source.dispose();
      await target.close();
      target.dispose();
    });
    await source.addAccount(
      'Original',
      AccountKind.cash,
      BigInt.from(100),
      FinanceController.today(),
    );
    await target.setTheme('dark');
    // A newly selected onboarding currency does not prevent a restore.
    await target.setCurrency('USD');
    final text = await source.portableBackup.snapshot();
    final d = jsonDecode(text) as Map<String, dynamic>;
    d['tables']['outbox_table'][0]['payload_hash'] = 'changed';
    await expectLater(
      target.portableBackup.preview(jsonEncode(d)),
      throwsA(isA<BackupProblem>()),
    );
    final duplicate = jsonDecode(text) as Map<String, dynamic>;
    duplicate['tables']['accounts_table'].add(
      duplicate['tables']['accounts_table'][0],
    );
    final preview = await target.portableBackup.preview(jsonEncode(duplicate));
    // Failure occurs after DELETE/INSERT begins, proving transactional rollback.
    await expectLater(target.restoreBackup(preview), throwsA(anything));
    expect(
      await target.database.select(target.database.accountsTable).get(),
      isEmpty,
    );
    final meta = await target.database
        .select(target.database.vaultMetaTable)
        .getSingle();
    expect(meta.currencyCode, 'USD');
    expect(meta.themePreference, 'dark');
    expect(
      (await target.database.select(target.database.outboxTable).get())
          .single
          .commandKind,
      'set_currency',
    );
    expect(target.saving, false);
    final valid = await target.portableBackup.preview(text);
    await target.restoreBackup(valid);
    expect(target.state.accounts.values.single.balanceMinor, BigInt.from(100));
    expect(target.state.currencyCode, 'PKR');
  });
}
