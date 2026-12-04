import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/ledger_commands.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';

import 'support/fake_canonical_server.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  Future<FinanceController> device() async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    return c;
  }

  test('archived categories reject new selections but an existing bill can still be paid', () async {
    final c = await device();
    final date = FinanceController.today();
    await c.addAccount('Bank', AccountKind.bank, BigInt.from(100000), date);
    final account = c.state.accounts.keys.single;
    final person = await c.addPerson('A', 'Friend');
    await c.record(
      kind: MovementKind.expense,
      accountId: account,
      amount: BigInt.from(1000),
      date: date,
      categoryId: 'cat_shopping',
    );
    final expense = c.state.entries.last;
    await c.addBill(
      operationId: 'existing_bill',
      title: 'Existing',
      amount: BigInt.from(5000),
      date: date,
      categoryId: 'cat_food',
    );
    final bill = c.state.obligations.keys.single;
    await c.editCategory(
      c.state.categories['cat_food']!.copyWith(archived: true),
    );
    final before = await c.database.select(c.database.outboxTable).get();
    final entries = c.state.entries.length;
    for (final save in <Future<void> Function()>[
      () => c.record(
        kind: MovementKind.expense,
        accountId: account,
        amount: BigInt.from(1000),
        date: date,
        categoryId: 'cat_food',
      ),
      () => c.record(
        kind: MovementKind.refund,
        accountId: account,
        amount: BigInt.from(1000),
        date: date,
        categoryId: 'cat_food',
      ),
      () => c.record(
        kind: MovementKind.recoverable,
        accountId: account,
        personId: person,
        amount: BigInt.from(1000),
        recoverableAmount: BigInt.from(500),
        date: date,
        categoryId: 'cat_food',
      ),
      () => c.addBill(
        operationId: 'new_bill',
        title: 'New',
        amount: BigInt.from(1000),
        date: date,
        categoryId: 'cat_food',
      ),
      () => c.setBudget(
        operationId: 'new_limit',
        categoryId: 'cat_food',
        month: date.substring(0, 7),
        limit: BigInt.from(1000),
        futureMonths: true,
      ),
      () => c.recategorize(expense.id, 'cat_food'),
    ]) {
      await expectLater(
        save(),
        throwsA(
          isA<DomainValidationException>().having(
            (e) => e.code,
            'code',
            'category_archived',
          ),
        ),
      );
    }
    expect(c.state.entries, hasLength(entries));
    expect(
      await c.database.select(c.database.outboxTable).get(),
      hasLength(before.length),
    );
    await c.payBill(
      operationId: 'pay_existing',
      billId: bill,
      accountId: account,
      amount: BigInt.from(5000),
      date: date,
    );
    expect(c.state.obligations[bill]!.isClosed, isTrue);
    expect(
      c.state.categorySpentForMonth('cat_food', date.substring(0, 7)),
      BigInt.from(5000),
    );
  });

  test(
    '1200 paid, 800 receivable, 400 expense; receipt changes no spending',
    () async {
      final c = await device();
      await c.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(1000000),
        '2026-12-01',
      );
      final account = c.state.accounts.keys.single;
      final person = await c.addPerson('A', '');
      await c.record(
        kind: MovementKind.recoverable,
        accountId: account,
        personId: person,
        amount: BigInt.from(120000),
        recoverableAmount: BigInt.from(80000),
        categoryId: 'cat_food',
        date: '2026-12-02',
      );
      expect(c.state.accounts[account]!.balanceMinor, BigInt.from(880000));
      expect(c.state.personSummary(person).owedToYouMinor, BigInt.from(80000));
      expect(
        c.state.categorySpentForMonth('cat_food', '2026-12'),
        BigInt.from(40000),
      );
      await c.record(
        kind: MovementKind.receive,
        accountId: account,
        personId: person,
        amount: BigInt.from(80000),
        date: '2026-12-02',
      );
      expect(c.state.accounts[account]!.balanceMinor, BigInt.from(960000));
      expect(
        c.state.categorySpentForMonth('cat_food', '2026-12'),
        BigInt.from(40000),
      );
      await c.record(
        kind: MovementKind.refund,
        accountId: account,
        amount: BigInt.from(10000),
        categoryId: 'cat_food',
        date: '2026-12-02',
      );
      expect(
        c.state.categorySpentForMonth('cat_food', '2026-12'),
        BigInt.from(30000),
      );
    },
  );
  test('category changes append history; correction is atomic on invalid replacement', () async {
    final c = await device();
    await c.addAccount(
      'Cash',
      AccountKind.cash,
      BigInt.from(100000),
      '2026-12-01',
    );
    final account = c.state.accounts.keys.single;
    await c.record(
      kind: MovementKind.expense,
      accountId: account,
      amount: BigInt.from(10000),
      date: '2026-12-02',
      categoryId: 'cat_food',
    );
    final original = c.state.entries.last;
    await c.recategorize(original.id, 'cat_shopping');
    expect(
      c.state.entries.firstWhere((e) => e.id == original.id).categoryId,
      'cat_food',
    );
    expect(c.state.categorySpentForMonth('cat_food', '2026-12'), BigInt.zero);
    expect(
      c.state.categorySpentForMonth('cat_shopping', '2026-12'),
      BigInt.from(10000),
    );
    final count = c.state.entries.length;
    await expectLater(
      c.record(
        kind: MovementKind.expense,
        accountId: account,
        amount: BigInt.from(200000),
        date: '2026-12-02',
        correctionEntryId: original.id,
      ),
      throwsA(isA<DomainValidationException>()),
    );
    expect(c.state.entries.length, count);
    expect(
      c.state.entries.firstWhere((e) => e.id == original.id).isReversed,
      false,
    );
    await c.record(
      kind: MovementKind.expense,
      accountId: account,
      amount: BigInt.from(20000),
      date: '2026-12-02',
      categoryId: 'cat_shopping',
      correctionEntryId: original.id,
    );
    expect(c.state.accounts[account]!.balanceMinor, BigInt.from(80000));
    expect(
      c.state.entries.where((e) => e.kind == LedgerEntryKind.reversal).length,
      1,
    );
    expect(
      c.state.categorySpentForMonth('cat_shopping', '2026-12'),
      BigInt.from(20000),
    );
  });
  test('two offline devices retain independent movements; lost acknowledgment deduplicates', () async {
    final a = await device(),
        b = await device(),
        server = FakeCanonicalServer();
    a.connectSync(server, automatic: false);
    b.connectSync(server, automatic: false);
    await a.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(1000000),
      '2026-12-01',
    );
    await a.sync!.run();
    await b.sync!.run();
    final id = a.state.accounts.keys.single;
    await a.record(
      kind: MovementKind.expense,
      accountId: id,
      amount: BigInt.from(120000),
      date: '2026-12-02',
      categoryId: 'cat_food',
    );
    await b.record(
      kind: MovementKind.expense,
      accountId: id,
      amount: BigInt.from(80000),
      date: '2026-12-02',
      categoryId: 'cat_shopping',
    );
    server.loseResponse = true;
    await a.sync!.run();
    expect(a.sync!.pendingCount, 1);
    await a.sync!.run();
    await b.sync!.run();
    await a.sync!.run();
    expect(a.state.accounts[id]!.balanceMinor, BigInt.from(800000));
    expect(b.state.accounts[id]!.balanceMinor, BigInt.from(800000));
    expect(
      server.state.entries
          .where((e) => e.kind == LedgerEntryKind.expense)
          .length,
      2,
    );
    expect(a.sync!.pendingCount, 0);
    expect(
      a.state.entries.every((e) => e.syncStatus == SyncItemStatus.accepted),
      true,
    );
  });
  test(
    'stale edits retain intent for review and preserve server state',
    () async {
      final a = await device(),
          b = await device(),
          server = FakeCanonicalServer();
      a.connectSync(server, automatic: false);
      b.connectSync(server, automatic: false);
      await a.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(100000),
        '2026-12-01',
      );
      await a.sync!.run();
      await b.sync!.run();
      final id = a.state.accounts.keys.single;
      await a.editAccount(id, 'Primary', false);
      await b.editAccount(id, 'Stale rename', true);
      await a.sync!.run();
      await b.sync!.run();
      expect(b.state.accounts[id]!.name, 'Primary');
      expect(b.state.accounts[id]!.archived, false);
      expect(b.sync!.reviewCount, 1);
      final review = (await b.sync!.listReviews()).single;
      expect(review.payload['name'], 'Stale rename');
      await b.sync!.dismiss(review.operationId);
      expect(b.sync!.reviewCount, 0);
    },
  );
  test(
    'all emitted controller commands replay to the same financial projection',
    () async {
      final c = await device();
      await c.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(1000000),
        '2026-12-01',
      );
      final account = c.state.accounts.keys.single,
          person = await c.addPerson('A', 'Friend');
      await c.setBudget(
        operationId: 'budget',
        categoryId: 'cat_food',
        month: '2026-12',
        limit: BigInt.from(100000),
        futureMonths: true,
      );
      await c.record(
        kind: MovementKind.lend,
        accountId: account,
        personId: person,
        amount: BigInt.from(50000),
        date: '2026-12-02',
      );
      await c.record(
        kind: MovementKind.receive,
        accountId: account,
        personId: person,
        amount: BigInt.from(20000),
        date: '2026-12-02',
      );
      await c.correctBalance(
        operationId: 'correct',
        accountId: account,
        value: BigInt.from(950000),
        date: '2026-12-02',
        explanation: 'Counted',
      );
      var replay = LedgerState.withDefaults();
      for (final row in await c.database.select(c.database.outboxTable).get()) {
        replay = LedgerCommands.apply(
          replay,
          row.opId,
          row.commandKind,
          jsonDecode(row.payloadJson) as Map<String, dynamic>,
        ).state;
      }
      expect(LedgerCodec.encode(replay), LedgerCodec.encode(c.state));
    },
  );
  test(
    'archive retains balances, source history and replayable audit',
    () async {
      final c = await device();
      await c.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(100000),
        '2026-12-01',
      );
      final id = c.state.accounts.keys.single;
      await c.record(
        kind: MovementKind.expense,
        accountId: id,
        amount: BigInt.from(10000),
        date: '2026-12-02',
        categoryId: 'cat_food',
      );
      final original = c.state.entries.last;
      await c.archiveEntry(original.id, true);
      expect(c.state.isEntryArchived(original), true);
      expect(c.state.accounts[id]!.balanceMinor, BigInt.from(90000));
      expect(
        c.state.categorySpentForMonth('cat_food', '2026-12'),
        BigInt.from(10000),
      );
      await c.archiveEntry(original.id, false);
      expect(c.state.isEntryArchived(original), false);
      expect(c.state.entries.where((e) => e.id == original.id).length, 1);
    },
  );
  test('private profile/photo sync, removal and encrypted-backup snapshot round trip', () async {
    const photo =
        'data:image;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jCioAAAAASUVORK5CYII=';
    final a = await device(),
        b = await device(),
        target = await device(),
        server = FakeCanonicalServer();
    a.connectSync(server, automatic: false);
    b.connectSync(server, automatic: false);
    await a.setProfile(name: 'Owner', color: '#69D8BD', photo: photo);
    final person = await a.addPerson('A', 'Friend');
    await a.editPerson(a.state.people[person]!.copyWith(photoPath: photo));
    final backup = await a.portableBackup.snapshot();
    expect(backup, contains(photo));
    final preview = await target.portableBackup.preview(backup);
    await target.restoreBackup(preview);
    expect(target.profileName, 'Owner');
    expect(target.profilePhoto, photo);
    expect(target.state.people[person]!.photoPath, photo);
    await a.sync!.run();
    await b.sync!.run();
    expect(b.profileName, 'Owner');
    expect(b.profilePhoto, photo);
    expect(b.state.people[person]!.photoPath, photo);
    await b.editPerson(b.state.people[person]!.copyWith(clearPhoto: true));
    await b.setProfile(name: 'Owner', color: '#69D8BD');
    await b.sync!.run();
    await a.sync!.run();
    expect(a.profilePhoto, isNull);
    expect(a.state.people[person]!.photoPath, isNull);
  });
  test(
    'recovered epoch preserves device copy until explicit reconciliation',
    () async {
      final c = await device(), server = FakeCanonicalServer();
      c.connectSync(server, automatic: false);
      await c.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(100000),
        '2026-12-01',
      );
      await c.sync!.run();
      final id = c.state.accounts.keys.single;
      server.state = LedgerState.withDefaults();
      server.receipts.clear();
      server.cursor = 0;
      server.epoch = 2;
      await c.sync!.run();
      expect(c.sync!.recoveryEpoch, 2);
      expect(c.state.accounts[id]!.balanceMinor, BigInt.from(100000));
      await c.sync!.acceptRecovery();
      expect(c.sync!.error, isNull);
      expect(server.state.accounts[id]!.balanceMinor, BigInt.from(100000));
      expect(c.sync!.pendingCount, 0);
    },
  );
  test(
    'schema 1 upgrade preserves existing balances and preferences',
    () async {
      final folder = await Directory.systemTemp.createTemp('hisaab_upgrade_');
      final file = File('${folder.path}/vault.sqlite');
      var c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase(file)),
      );
      await c.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(987654321),
        '2026-12-01',
      );
      await c.setTheme('dark');
      await c.database.customStatement('DROP TABLE device_preferences');
      await c.database.customStatement('PRAGMA user_version=1');
      await c.close();
      c.dispose();
      c = await FinanceController.attach(HisaabDatabase(NativeDatabase(file)));
      expect(
        c.state.accounts.values.single.balanceMinor,
        BigInt.from(987654321),
      );
      expect(c.themePreference, 'dark');
      expect(await c.database.preference('profileName'), isNull);
      await c.close();
      c.dispose();
      await folder.delete(recursive: true);
    },
  );
  test(
    'review status is visible even when the following canonical pull fails',
    () async {
      final a = await device(),
          b = await device(),
          server = FakeCanonicalServer();
      a.connectSync(server, automatic: false);
      b.connectSync(server, automatic: false);
      await a.addAccount(
        'Cash',
        AccountKind.cash,
        BigInt.from(100000),
        '2026-12-01',
      );
      await a.sync!.run();
      await b.sync!.run();
      final account = a.state.accounts.keys.single;
      await a.record(
        kind: MovementKind.expense,
        accountId: account,
        amount: BigInt.from(50000),
        date: '2026-12-02',
      );
      await a.sync!.run();
      await b.record(
        kind: MovementKind.expense,
        accountId: account,
        amount: BigInt.from(70000),
        date: '2026-12-02',
      );
      server.failAfterReview = true;
      await b.sync!.run();
      expect(b.sync!.reviewCount, 1);
      expect(b.sync!.error, isNotNull);
      expect(b.state.entries.last.syncStatus, SyncItemStatus.needsReview);
      await b.sync!.run();
      expect(b.state.accounts[account]!.balanceMinor, BigInt.from(50000));
      expect(
        (await b.sync!.listReviews()).single.payload['amountMinor'],
        '70000',
      );
    },
  );
  test('a new synced device can back up and restore accepted records from another device', () async {
    final a = await device(),
        b = await device(),
        target = await device(),
        server = FakeCanonicalServer();
    a.connectSync(server, automatic: false);
    b.connectSync(server, automatic: false);
    await a.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(1000000),
      '2026-12-01',
    );
    final account = a.state.accounts.keys.single;
    final person = await a.addPerson('A', 'Friend');
    await a.record(
      kind: MovementKind.recoverable,
      accountId: account,
      personId: person,
      amount: BigInt.from(120000),
      recoverableAmount: BigInt.from(80000),
      categoryId: 'cat_food',
      date: '2026-12-02',
    );
    await a.sync!.run();
    await b.sync!.run();
    expect(await b.database.select(b.database.outboxTable).get(), isEmpty);
    final snapshot = await b.portableBackup.snapshot();
    final preview = await target.portableBackup.preview(snapshot);
    await target.restoreBackup(preview);
    expect(target.state.accounts[account]!.balanceMinor, BigInt.from(880000));
    expect(
      target.state.personSummary(person).owedToYouMinor,
      BigInt.from(80000),
    );
    expect(
      target.state.categorySpentForMonth('cat_food', '2026-12'),
      BigInt.from(40000),
    );
    expect(
      target.state.entries.map((e) => e.id),
      b.state.entries.map((e) => e.id),
    );
  });
  test(
    'offline currency intent is reviewed without relabeling money',
    () async {
      final a = await device(),
          b = await device(),
          server = FakeCanonicalServer();
      a.connectSync(server, automatic: false);
      b.connectSync(server, automatic: false);
      await a.addAccount(
        'PKR bank',
        AccountKind.bank,
        BigInt.from(100000),
        '2026-12-01',
      );
      await a.sync!.run();
      await b.setCurrency('USD');
      await b.addAccount(
        'Dollar cash',
        AccountKind.cash,
        BigInt.from(50000),
        '2026-12-01',
      );
      await b.sync!.run();
      expect(b.sync!.error, isNull);
      expect(b.state.currencyCode, 'PKR');
      expect(b.state.accounts.values.single.name, 'PKR bank');
      final review = (await b.sync!.listReviews()).singleWhere(
        (r) => r.kind == 'create_account',
      );
      expect(review.payload['_currency'], 'USD');
      expect(review.payload['amountMinor'], '50000');
      expect(
        server.state.accounts.values.single.balanceMinor,
        BigInt.from(100000),
      );
    },
  );
  test('financial commands require their original currency on the server', () {
    final state = LedgerState.withDefaults();
    final payload = <String, dynamic>{
      'id': 'bank',
      'name': 'Bank',
      'kind': 'bank',
      'amountMinor': '50000',
      'date': '2026-12-01',
    };
    expect(
      () => LedgerCommands.apply(state, 'missing', 'create_account', payload),
      throwsA(
        isA<DomainValidationException>().having(
          (e) => e.code,
          'code',
          'currency_required',
        ),
      ),
    );
    expect(
      () => LedgerCommands.apply(state, 'mismatch', 'create_account', {
        ...payload,
        '_currency': 'USD',
      }),
      throwsA(
        isA<DomainValidationException>().having(
          (e) => e.code,
          'code',
          'currency_changed',
        ),
      ),
    );
    expect(state.accounts, isEmpty);
  });
  test(
    'illustrated choices survive command sync and portable restore',
    () async {
      final a = await device(),
          b = await device(),
          target = await device(),
          server = FakeCanonicalServer();
      a.connectSync(server, automatic: false);
      b.connectSync(server, automatic: false);
      final person = await a.addPerson(
        'A',
        'Friend',
        avatarSeed: 3,
        avatarColorHex: '#EFA5CE',
      );
      await a.setProfile(name: 'Me', color: '#A798FF', avatarSeed: 6);
      await a.sync!.run();
      await b.sync!.run();
      expect(b.state.people[person]!.avatarSeed, 3);
      expect(b.profileAvatarSeed, 6);
      final snapshot = await b.portableBackup.snapshot();
      await target.restoreBackup(await target.portableBackup.preview(snapshot));
      expect(target.state.people[person]!.avatarSeed, 3);
      expect(target.profileAvatarSeed, 6);
      expect(target.state.people[person]!.photoPath, isNull);
    },
  );
}
