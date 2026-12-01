import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/domain/money.dart';

void main() {
  test('unsupported currency cannot silently relabel records', () {
    expect(
      () => LedgerState.withDefaults().changeCurrency('ZZZ'),
      throwsA(isA<DomainValidationException>()),
    );
  });
  late Directory folder;
  late File file;
  final key = List.filled(32, 'c5').join(); // Synthetic test key.
  HisaabDatabase open() => HisaabDatabase(
    HisaabDatabase.openEncrypted(file, hexKey64: key, inBackground: false),
  );
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    folder = await Directory.systemTemp.createTemp('hisaab_alpha_test_');
    file = File('${folder.path}/test.sqlite');
  });
  tearDown(() async {
    await folder.delete(recursive: true);
  });

  test(
    'recording one movement does not rewrite the entire saved history',
    () async {
      final controller = await FinanceController.attach(open());
      try {
        final date = FinanceController.today();
        await controller.addAccount(
          'Bank',
          AccountKind.bank,
          BigInt.zero,
          date,
        );
        final account = controller.state.accounts.keys.single;
        for (var i = 0; i < 50; i++) {
          await controller.record(
            kind: MovementKind.income,
            accountId: account,
            amount: BigInt.from(100),
            date: date,
          );
        }
        final before =
            (await controller.database
                    .customSelect('SELECT total_changes() AS n')
                    .getSingle())
                .read<int>('n');
        await controller.record(
          kind: MovementKind.income,
          accountId: account,
          amount: BigInt.from(100),
          date: date,
        );
        final after =
            (await controller.database
                    .customSelect('SELECT total_changes() AS n')
                    .getSingle())
                .read<int>('n');
        expect(after - before, lessThan(8));
        expect(controller.state.entries, hasLength(52));
        expect(
          controller.state.accounts[account]!.balanceMinor,
          BigInt.from(5100),
        );
      } finally {
        await controller.close();
        controller.dispose();
      }
    },
  );

  test(
    'appearance and touch feedback survive encrypted database reopen',
    () async {
      final controller = await FinanceController.attach(open());
      expect(controller.hapticsEnabled, isTrue);
      expect(controller.themePreference, 'system');
      await controller.setHaptics(false);
      await controller.setTheme('dark');
      await expectLater(controller.setTheme('invalid'), throwsArgumentError);
      await controller.close();
      controller.dispose();
      final reopened = await FinanceController.attach(open());
      try {
        expect(reopened.hapticsEnabled, isFalse);
        expect(reopened.themePreference, 'dark');
        expect(reopened.state.entries, isEmpty);
        expect(
          await reopened.database.select(reopened.database.outboxTable).get(),
          isEmpty,
        );
      } finally {
        await reopened.close();
        reopened.dispose();
      }
    },
  );

  test('account-person-loan-partial-receipt persists exact linked state after reopening', () async {
    final controller = await FinanceController.attach(open());
    final date = FinanceController.today();
    await controller.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(1000000),
      date,
    );
    await controller.addPerson('Ahsaan', 'Brother');
    final bank = controller.state.accounts.keys.single;
    final person = controller.state.people.keys.single;
    await controller.record(
      kind: MovementKind.lend,
      accountId: bank,
      personId: person,
      amount: BigInt.from(200000),
      date: date,
    );
    await controller.record(
      kind: MovementKind.receive,
      accountId: bank,
      personId: person,
      amount: BigInt.from(50000),
      date: date,
    );
    await controller.close();
    controller.dispose();
    final reopened = await FinanceController.attach(open());
    try {
      expect(reopened.state.accounts[bank]!.balanceMinor, BigInt.from(850000));
      expect(
        reopened.state.obligations.values.single.remainingMinor,
        BigInt.from(150000),
      );
      expect(
        reopened.state.computeHomeTotals().netWorthMinor,
        BigInt.from(1000000),
      );
      expect(reopened.state.entries, hasLength(3));
      expect(
        await reopened.database.select(reopened.database.outboxTable).get(),
        hasLength(4),
      );
      expect(reopened.state.personSummary(person).youOweMinor, BigInt.zero);
    } finally {
      await reopened.close();
      reopened.dispose();
    }
  });

  test('failed write rolls back; same operation retry returns once; changed intent fails', () async {
    final controller = await FinanceController.attach(open());
    final db = controller.database;
    final date = FinanceController.today();
    Future<LedgerApplyResult> create({
      bool fault = false,
      String name = 'Bank',
    }) => db.commitMutation(
      vaultId: FinanceController.vaultId,
      opId: 'fixed-op',
      commandKind: 'create_account',
      payload: {'name': name, 'amountMinor': '1000000'},
      injectFault: fault,
      apply: (s) => s.createAccount(
        accountId: 'bank',
        opId: 'fixed-op',
        name: name,
        kind: AccountKind.bank,
        openingBalanceMinor: BigInt.from(1000000),
        openingDate: date,
      ),
    );
    try {
      await expectLater(create(fault: true), throwsStateError);
      expect(
        (await db.loadLedgerState(vaultId: FinanceController.vaultId)).accounts,
        isEmpty,
      );
      expect(await db.select(db.outboxTable).get(), isEmpty);
      await create();
      await create();
      await expectLater(create(name: 'Changed'), throwsStateError);
      expect(await db.select(db.outboxTable).get(), hasLength(1));
      expect(
        (await db.loadLedgerState(vaultId: FinanceController.vaultId)).entries,
        hasLength(1),
      );
    } finally {
      await controller.close();
      controller.dispose();
    }
  });

  test(
    'initialization preserves category edits and rejects another vault owner',
    () async {
      final controller = await FinanceController.attach(open());
      final db = controller.database;
      try {
        await (db.update(db.categoriesTable)
              ..where((t) => t.id.equals('cat_food')))
            .write(const CategoriesTableCompanion(name: Value('Meals')));
        await db.initializeVaultIfNeeded(
          vaultId: FinanceController.vaultId,
          ownerId: FinanceController.ownerId,
          currencyCode: 'PKR',
        );
        expect(
          (await db.loadLedgerState(vaultId: FinanceController.vaultId))
              .categories['cat_food']!
              .name,
          'Meals',
        );
        await expectLater(
          db.initializeVaultIfNeeded(
            vaultId: 'other',
            ownerId: 'other',
            currencyCode: 'USD',
          ),
          throwsStateError,
        );
      } finally {
        await controller.close();
        controller.dispose();
      }
    },
  );

  test('form retries retain stable account/person identity', () async {
    final controller = await FinanceController.attach(open());
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        await controller.addAccount(
          'Bank',
          AccountKind.bank,
          BigInt.from(1000000),
          FinanceController.today(),
          operationId: 'account-form-retry',
        );
        await controller.addPerson(
          'Ahsaan',
          'Brother',
          operationId: 'person-form-retry',
        );
      }
      expect(controller.state.accounts, hasLength(1));
      expect(controller.state.people, hasLength(1));
      expect(controller.state.entries, hasLength(1));
      expect(
        await controller.database.select(controller.database.outboxTable).get(),
        hasLength(2),
      );
    } finally {
      await controller.close();
      controller.dispose();
    }
  });

  test(
    'invalid calendar dates and spaced digit concatenation are rejected',
    () {
      final s = LedgerState.withDefaults();
      for (final date in ['2026-02-30', '2026-13-01', '2026-00-10']) {
        expect(
          () => s.createAccount(
            accountId: 'x',
            opId: 'x',
            name: 'Bank',
            kind: AccountKind.bank,
            openingBalanceMinor: BigInt.zero,
            openingDate: date,
          ),
          throwsA(isA<DomainValidationException>()),
        );
      }
      expect(
        () => MoneyCodec.parseMinorUnits('1 2'),
        throwsA(isA<MoneyParseException>()),
      );
    },
  );
}
