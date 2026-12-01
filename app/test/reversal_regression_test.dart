import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';

BigInt units(int value) => BigInt.from(value) * BigInt.from(100);
LedgerState base({AccountKind kind = AccountKind.bank}) =>
    LedgerState.withDefaults()
        .upsertPerson(
          const Person(
            id: 'p',
            name: 'Existing person',
            avatarColorHex: '#A798FF',
            avatarSeed: 1,
          ),
        )
        .createAccount(
          accountId: 'a',
          opId: 'open',
          name: 'Account',
          kind: kind,
          openingBalanceMinor: units(1000),
          openingDate: '2026-11-01',
        )
        .state;

void main() {
  for (final direction in ObligationDirection.values) {
    test(
      'reversal retains active write-off protection for ${direction.name}',
      () {
        var s = base()
            .recordNewLoan(
              opId: 'loan',
              obligationId: 'o',
              personId: 'p',
              accountId: 'a',
              direction: direction,
              amountMinor: units(200),
              effectiveDate: '2026-11-02',
            )
            .state;
        s = s
            .recordSettlement(
              opId: 'payment',
              personId: 'p',
              accountId: 'a',
              direction: direction,
              amountMinor: units(50),
              effectiveDate: '2026-11-03',
            )
            .state;
        s = s
            .forgiveObligation(
              opId: 'waive',
              obligationId: 'o',
              amountMinor: units(20),
              effectiveDate: '2026-11-04',
              reason: 'Agreed correction',
            )
            .state;
        s = s
            .reverseEntry(
              opId: 'undo_payment',
              entryId: 'entry_payment',
              effectiveDate: '2026-11-05',
            )
            .state;
        expect(
          () => s.reverseEntry(
            opId: 'too_early',
            entryId: 'entry_loan',
            effectiveDate: '2026-11-05',
          ),
          throwsA(isA<DomainValidationException>()),
        );
        s = s
            .reverseEntry(
              opId: 'undo_waiver',
              entryId: 'entry_waive',
              effectiveDate: '2026-11-05',
            )
            .state;
        s = s
            .reverseEntry(
              opId: 'undo_loan',
              entryId: 'entry_loan',
              effectiveDate: '2026-11-05',
            )
            .state;
        expect(s.accounts['a']!.balanceMinor, units(1000));
        expect(s.obligations, isEmpty);
        expect(
          s.entries.where((e) => e.kind == LedgerEntryKind.reversal),
          hasLength(3),
        );
      },
    );
  }

  test('bank overdraft remains permitted when reversing consumed income', () {
    var s = base()
        .recordIncome(
          opId: 'income',
          accountId: 'a',
          amountMinor: units(100),
          effectiveDate: '2026-11-02',
        )
        .state;
    s = s
        .recordExpense(
          opId: 'spent',
          accountId: 'a',
          amountMinor: units(1100),
          effectiveDate: '2026-11-03',
        )
        .state;
    s = s
        .reverseEntry(
          opId: 'undo',
          entryId: 'entry_income',
          effectiveDate: '2026-11-04',
        )
        .state;
    expect(s.accounts['a']!.balanceMinor, units(-100));
  });

  test(
    'transfer reversal validates the destination before returning a new state',
    () {
      var s = base()
          .createAccount(
            accountId: 'cash',
            opId: 'open_cash',
            name: 'Cash',
            kind: AccountKind.cash,
            openingBalanceMinor: BigInt.zero,
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .recordTransfer(
            opId: 'move',
            fromAccountId: 'a',
            toAccountId: 'cash',
            amountMinor: units(100),
            effectiveDate: '2026-11-02',
          )
          .state;
      s = s
          .recordExpense(
            opId: 'spent',
            accountId: 'cash',
            amountMinor: units(100),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(
        () => s.reverseEntry(
          opId: 'undo',
          entryId: 'entry_move',
          effectiveDate: '2026-11-04',
        ),
        throwsA(isA<DomainValidationException>()),
      );
      expect(s.accounts['a']!.balanceMinor, units(900));
      expect(s.accounts['cash']!.balanceMinor, BigInt.zero);
      expect(
        s.entries.singleWhere((e) => e.id == 'entry_move').isReversed,
        isFalse,
      );
    },
  );

  test(
    'rejected reversal preserves persisted balances, history and outbox',
    () async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      final date = FinanceController.today();
      await c.addAccount('Cash', AccountKind.cash, BigInt.zero, date);
      final accountId = c.state.accounts.keys.single;
      await c.record(
        kind: MovementKind.income,
        accountId: accountId,
        amount: units(100),
        date: date,
        operationId: 'income',
      );
      await c.record(
        kind: MovementKind.expense,
        accountId: accountId,
        amount: units(100),
        date: date,
      );
      final outboxBefore = await c.database
          .select(c.database.outboxTable)
          .get();
      await expectLater(
        c.reverse('entry_income', 'Wrong income'),
        throwsA(isA<DomainValidationException>()),
      );
      final saved = await c.database.loadLedgerState(
        vaultId: FinanceController.vaultId,
      );
      expect(saved.accounts[accountId]!.balanceMinor, BigInt.zero);
      expect(saved.entries, hasLength(3));
      expect(
        saved.entries.singleWhere((e) => e.id == 'entry_income').isReversed,
        isFalse,
      );
      expect(
        await c.database.select(c.database.outboxTable).get(),
        hasLength(outboxBefore.length),
      );
      expect(c.saving, isFalse);
    },
  );
  test(
    'R01 reversed payment must not permanently block reversing its loan',
    () {
      var s = base()
          .recordNewLoan(
            opId: 'loan',
            obligationId: 'o',
            personId: 'p',
            accountId: 'a',
            direction: ObligationDirection.receivable,
            amountMinor: units(200),
            effectiveDate: '2026-11-02',
          )
          .state;
      s = s
          .recordSettlement(
            opId: 'receipt',
            personId: 'p',
            accountId: 'a',
            direction: ObligationDirection.receivable,
            amountMinor: units(50),
            effectiveDate: '2026-11-03',
          )
          .state;
      s = s
          .reverseEntry(
            opId: 'undoReceipt',
            entryId: 'entry_receipt',
            effectiveDate: '2026-11-04',
          )
          .state;
      s = s
          .reverseEntry(
            opId: 'undoLoan',
            entryId: 'entry_loan',
            effectiveDate: '2026-11-04',
          )
          .state;
      expect(s.accounts['a']!.balanceMinor, units(1000));
      expect(s.obligations, isEmpty);
    },
  );
  test(
    'R02 reversing consumed income must not create negative cash silently',
    () {
      var s = base(kind: AccountKind.cash)
          .recordIncome(
            opId: 'income',
            accountId: 'a',
            amountMinor: units(100),
            effectiveDate: '2026-11-02',
          )
          .state;
      s = s
          .recordExpense(
            opId: 'spent',
            accountId: 'a',
            amountMinor: units(1100),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(
        () => s.reverseEntry(
          opId: 'undo',
          entryId: 'entry_income',
          effectiveDate: '2026-11-04',
        ),
        throwsA(isA<DomainValidationException>()),
      );
    },
  );
}
