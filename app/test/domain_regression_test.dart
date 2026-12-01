import 'package:flutter_test/flutter_test.dart';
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
  test('an earlier balance total cannot replace later source or destination movements', () {
    final s = base()
        .createAccount(
          accountId: 'cash',
          opId: 'cash',
          name: 'Cash',
          kind: AccountKind.cash,
          openingBalanceMinor: BigInt.zero,
          openingDate: '2026-11-01',
        )
        .state
        .recordTransfer(
          opId: 'later',
          fromAccountId: 'a',
          toAccountId: 'cash',
          amountMinor: units(100),
          effectiveDate: '2026-11-03',
        )
        .state;
    for (final accountId in ['a', 'cash']) {
      expect(
        () => s.correctAccountBalance(
          opId: 'old_$accountId',
          accountId: accountId,
          targetBalanceMinor: units(500),
          effectiveDate: '2026-11-02',
          explanation: 'Earlier balance total',
        ),
        throwsA(isA<DomainValidationException>()),
      );
    }
    final corrected = s
        .correctAccountBalance(
          opId: 'current',
          accountId: 'a',
          targetBalanceMinor: units(950),
          effectiveDate: '2026-11-03',
          explanation: 'Checked after the transfer',
        )
        .state;
    expect(s.accounts['a']!.balanceMinor, units(900));
    expect(s.accounts['cash']!.balanceMinor, units(100));
    expect(corrected.accounts['a']!.balanceMinor, units(950));
    expect(corrected.entries.last.netWorthDeltaMinor, units(50));
    expect(corrected.categorySpentForMonth('cat_food', '2026-11'), BigInt.zero);
  });

  test('invalid calendar months do not create budget history', () {
    final s = base();
    for (final month in ['2026-00', '2026-13', '2026-1', '2026-xx']) {
      expect(
        () => s.setBudgetLimit(
          ruleId: 'invalid',
          categoryId: 'cat_food',
          effectiveMonth: month,
          limitMinor: units(100),
          applyToFutureMonths: true,
        ),
        throwsA(isA<DomainValidationException>()),
      );
    }
    expect(s.budgetRules, isEmpty);
  });

  test('clearing bill category preserves earlier payment classifications', () {
    var s = base()
        .createBill(
          opId: 'bill',
          billId: 'bill',
          title: 'Bill',
          amountMinor: units(200),
          createdDate: '2026-11-01',
          defaultCategoryId: 'cat_food',
        )
        .state;
    s = s
        .payBill(
          opId: 'first',
          billId: 'bill',
          accountId: 'a',
          amountMinor: units(100),
          effectiveDate: '2026-11-02',
        )
        .state;
    s = s.updateBillDefaultCategory(billId: 'bill', categoryId: null);
    s = s
        .payBill(
          opId: 'second',
          billId: 'bill',
          accountId: 'a',
          amountMinor: units(100),
          effectiveDate: '2026-11-03',
        )
        .state;
    expect(s.obligations['bill']!.defaultCategoryId, isNull);
    expect(s.entries.last.categoryId, isNull);
    expect(s.categorySpentForMonth('cat_food', '2026-11'), units(100));
  });

  test(
    'contributions and withdrawals do not refresh the market valuation date',
    () {
      var s = base()
          .createAccount(
            accountId: 'i',
            opId: 'open_i',
            name: 'Investment',
            kind: AccountKind.invest,
            openingBalanceMinor: units(500),
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .recordTransfer(
            opId: 'in',
            fromAccountId: 'a',
            toAccountId: 'i',
            amountMinor: units(200),
            effectiveDate: '2026-11-02',
          )
          .state;
      s = s
          .recordTransfer(
            opId: 'out',
            fromAccountId: 'i',
            toAccountId: 'a',
            amountMinor: units(100),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(s.accounts['i']!.lastValuationDate, '2026-11-01');
      expect(s.accounts['i']!.balanceMinor, units(600));
      expect(s.computeHomeTotals().netWorthMinor, units(1500));
    },
  );

  test('opening, bill, recoverable and excess creation cannot overwrite existing obligations', () {
    final s = base()
        .addOpeningObligation(
          obligationId: 'existing',
          opId: 'old',
          personId: 'p',
          direction: ObligationDirection.receivable,
          amountMinor: units(100),
          createdDate: '2026-11-01',
        )
        .state;
    final attempts = <LedgerApplyResult Function()>[
      () => s.addOpeningObligation(
        obligationId: 'existing',
        opId: 'duplicate',
        personId: 'p',
        direction: ObligationDirection.payable,
        amountMinor: units(200),
        createdDate: '2026-11-02',
      ),
      () => s.createBill(
        opId: 'duplicate',
        billId: 'existing',
        title: 'Bill',
        amountMinor: units(200),
        createdDate: '2026-11-02',
      ),
      () => s.recordRecoverableExpense(
        opId: 'duplicate',
        obligationId: 'existing',
        accountId: 'a',
        personId: 'p',
        totalPaidMinor: units(200),
        recoverableMinor: units(100),
        effectiveDate: '2026-11-02',
      ),
      () => s.recordSettlement(
        opId: 'duplicate',
        personId: 'p',
        accountId: 'a',
        direction: ObligationDirection.receivable,
        amountMinor: units(200),
        effectiveDate: '2026-11-02',
        confirmExcessSplit: true,
        excessObligationId: 'existing',
      ),
    ];
    for (final attempt in attempts) {
      expect(attempt, throwsA(isA<DomainValidationException>()));
    }
    expect(s.accounts['a']!.balanceMinor, units(1000));
    expect(s.obligations['existing']!.remainingMinor, units(100));
    expect(s.computeHomeTotals().netWorthMinor, units(1100));
  });
  test('R03 a new loan must reject an existing obligation identity', () {
    final s = base()
        .recordNewLoan(
          opId: 'first',
          obligationId: 'same',
          personId: 'p',
          accountId: 'a',
          direction: ObligationDirection.receivable,
          amountMinor: units(200),
          effectiveDate: '2026-11-02',
        )
        .state;
    expect(
      () => s.recordNewLoan(
        opId: 'second',
        obligationId: 'same',
        personId: 'p',
        accountId: 'a',
        direction: ObligationDirection.receivable,
        amountMinor: units(300),
        effectiveDate: '2026-11-03',
      ),
      throwsA(isA<DomainValidationException>()),
    );
  });
  test(
    'R04 generic loan settlement must not bypass bill spending recognition',
    () {
      final s = base()
          .createBill(
            opId: 'bill',
            billId: 'b',
            title: 'Food',
            amountMinor: units(100),
            createdDate: '2026-11-10',
            personId: 'p',
            defaultCategoryId: 'cat_food',
          )
          .state;
      expect(
        () => s.recordSettlement(
          opId: 'bypass',
          personId: 'p',
          accountId: 'a',
          direction: ObligationDirection.payable,
          amountMinor: units(100),
          effectiveDate: '2026-11-11',
          allocations: [
            PaymentAllocation(obligationId: 'b', amountMinor: units(100)),
          ],
        ),
        throwsA(isA<DomainValidationException>()),
      );
    },
  );
  test(
    'R05 an earlier total valuation must not replace the latest current value',
    () {
      var s = LedgerState.withDefaults()
          .createAccount(
            accountId: 'i',
            opId: 'open',
            name: 'Investment',
            kind: AccountKind.invest,
            openingBalanceMinor: units(100),
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .recordInvestmentValuation(
            opId: 'latest',
            accountId: 'i',
            newTotalValueMinor: units(200),
            effectiveDate: '2026-11-20',
          )
          .state;
      expect(
        () => s.recordInvestmentValuation(
          opId: 'older',
          accountId: 'i',
          newTotalValueMinor: units(150),
          effectiveDate: '2026-11-10',
        ),
        throwsA(isA<DomainValidationException>()),
      );
      expect(s.accounts['i']!.balanceMinor, units(200));
      expect(s.accounts['i']!.lastValuationDate, '2026-11-20');
    },
  );
  test('R06 this and future months must supersede this month override', () {
    var s = base().setBudgetLimit(
      ruleId: 'only',
      categoryId: 'cat_food',
      effectiveMonth: '2026-11',
      limitMinor: units(1500),
      applyToFutureMonths: false,
    );
    s = s.setBudgetLimit(
      ruleId: 'future',
      categoryId: 'cat_food',
      effectiveMonth: '2026-11',
      limitMinor: units(2000),
      applyToFutureMonths: true,
    );
    expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-11'), units(2000));
    expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-12'), units(2000));
  });
}
