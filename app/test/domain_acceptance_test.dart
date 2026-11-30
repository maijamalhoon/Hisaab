import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/domain/money.dart';

BigInt pkr(num amount) => BigInt.from((amount * 100).round());

void main() {
  group('MoneyCodec strict parsing and 64-bit bounds', () {
    test('parses supported grouped integers and exact decimals', () {
      expect(MoneyCodec.parseMinorUnits('1,000'), BigInt.from(100000));
      expect(MoneyCodec.parseMinorUnits('1,00,000.50'), BigInt.from(10000050));
      expect(
        MoneyCodec.parseMinorUnits('9007199254740993', minorDigits: 0),
        BigInt.parse('9007199254740993'),
      );
      expect(MoneyCodec.parseMinorUnits('0', allowZero: true), BigInt.zero);
      expect(
        MoneyCodec.parseMinorUnits('-500', allowNegative: true),
        BigInt.from(-50000),
      );
    });

    test('rejects malformed, extra-decimal, and out-of-range inputs', () {
      for (final bad in ['123abc', '1e309', '1.005', '1,00', ',500', '']) {
        expect(
          () => MoneyCodec.parseMinorUnits(bad),
          throwsA(isA<MoneyParseException>()),
          reason: 'Expected rejection for "$bad"',
        );
      }
      expect(
        () => MoneyCodec.parseMinorUnits('99999999999999999999'),
        throwsA(
          isA<MoneyParseException>().having(
            (e) => e.code,
            'code',
            MoneyParseErrorCode.outOfRange,
          ),
        ),
      );
    });
  });

  group('Financial acceptance scenarios F01-F23', () {
    LedgerState baseWithBankAndPerson({
      BigInt? bankBalance,
      String openingDate = '2026-11-01',
    }) {
      var s = LedgerState.withDefaults(currencyCode: 'PKR');
      s = s.upsertPerson(
        const Person(
          id: 'p_a',
          name: 'Person A',
          avatarColorHex: '#A78BFA',
          avatarSeed: 1,
        ),
      );
      s = s.upsertPerson(
        const Person(
          id: 'p_b',
          name: 'Person B',
          avatarColorHex: '#0FBFA8',
          avatarSeed: 2,
        ),
      );
      s = s
          .createAccount(
            accountId: 'acc_bank',
            opId: 'op_open_bank',
            name: 'Bank',
            kind: AccountKind.bank,
            openingBalanceMinor: bankBalance ?? pkr(10000),
            openingDate: openingDate,
          )
          .state;
      return s;
    }

    test('F01-F03: lend, partial receipt, full receipt', () {
      var s = baseWithBankAndPerson();
      // F01: Lend 2,000 from bank to A
      s = s
          .recordNewLoan(
            opId: 'op_f01',
            obligationId: 'ob_1',
            personId: 'p_a',
            accountId: 'acc_bank',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(2000),
            effectiveDate: '2026-11-02',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(8000));
      expect(s.obligations['ob_1']!.remainingMinor, pkr(2000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(10000));

      // F02: Receive 500 into bank
      s = s
          .recordSettlement(
            opId: 'op_f02',
            personId: 'p_a',
            accountId: 'acc_bank',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(500),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(8500));
      expect(s.obligations['ob_1']!.remainingMinor, pkr(1500));
      expect(s.computeHomeTotals().netWorthMinor, pkr(10000));

      // F03: Receive remaining 1,500
      s = s
          .recordSettlement(
            opId: 'op_f03',
            personId: 'p_a',
            accountId: 'acc_bank',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(1500),
            effectiveDate: '2026-11-04',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(10000));
      expect(s.obligations['ob_1']!.isClosed, isTrue);
      expect(s.computeHomeTotals().netWorthMinor, pkr(10000));
    });

    test('F04-F05: borrow and repay principal', () {
      var s = baseWithBankAndPerson();
      s = s
          .recordNewLoan(
            opId: 'op_f04',
            obligationId: 'ob_b',
            personId: 'p_b',
            accountId: 'acc_bank',
            direction: ObligationDirection.payable,
            amountMinor: pkr(3000),
            effectiveDate: '2026-11-02',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(13000));
      expect(s.computeHomeTotals().youOweMinor, pkr(3000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(10000));

      s = s
          .recordSettlement(
            opId: 'op_f05',
            personId: 'p_b',
            accountId: 'acc_bank',
            direction: ObligationDirection.payable,
            amountMinor: pkr(1000),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(12000));
      expect(s.obligations['ob_b']!.remainingMinor, pkr(2000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(10000));
    });

    test(
      'F06-F07: opening receivable and opening payable without cash movement',
      () {
        var s = baseWithBankAndPerson();
        s = s
            .addOpeningObligation(
              obligationId: 'ob_r',
              opId: 'op_f06',
              personId: 'p_a',
              direction: ObligationDirection.receivable,
              amountMinor: pkr(2000),
              createdDate: '2026-10-15',
              dueDate: '2026-12-01',
            )
            .state;
        expect(s.accounts['acc_bank']!.balanceMinor, pkr(10000));
        expect(s.computeHomeTotals().netWorthMinor, pkr(12000));

        s = baseWithBankAndPerson();
        s = s
            .addOpeningObligation(
              obligationId: 'ob_p',
              opId: 'op_f07',
              personId: 'p_a',
              direction: ObligationDirection.payable,
              amountMinor: pkr(2000),
              createdDate: '2026-10-15',
              dueDate: '2026-12-10',
            )
            .state;
        expect(s.accounts['acc_bank']!.balanceMinor, pkr(10000));
        expect(s.computeHomeTotals().netWorthMinor, pkr(8000));
      },
    );

    test(
      'F08 & F20: opposite obligations with same person remain separate',
      () {
        var s = baseWithBankAndPerson();
        s = s
            .addOpeningObligation(
              obligationId: 'ob_1',
              opId: 'op_1',
              personId: 'p_a',
              direction: ObligationDirection.receivable,
              amountMinor: pkr(10000),
              createdDate: '2026-11-01',
            )
            .state;
        s = s
            .addOpeningObligation(
              obligationId: 'ob_2',
              opId: 'op_2',
              personId: 'p_a',
              direction: ObligationDirection.payable,
              amountMinor: pkr(4000),
              createdDate: '2026-11-01',
            )
            .state;
        final sum = s.personSummary('p_a');
        expect(sum.owedToYouMinor, pkr(10000));
        expect(sum.youOweMinor, pkr(4000));
        expect(sum.netMinor, pkr(6000));
        expect(sum.hasBothDirections, isTrue);
        expect(sum.allSettled, isFalse);

        // Even if net == 0, both obligations remain open (F20)
        s = s
            .addOpeningObligation(
              obligationId: 'ob_3',
              opId: 'op_3',
              personId: 'p_a',
              direction: ObligationDirection.payable,
              amountMinor: pkr(6000),
              createdDate: '2026-11-02',
            )
            .state;
        final netZero = s.personSummary('p_a');
        expect(netZero.netMinor, BigInt.zero);
        expect(netZero.allSettled, isFalse);
        expect(netZero.openCount, 3);
      },
    );

    test(
      'F09: oldest-first suggested allocation across multiple obligations',
      () {
        var s = baseWithBankAndPerson();
        s = s
            .addOpeningObligation(
              obligationId: 'ob_old',
              opId: 'op_1',
              personId: 'p_a',
              direction: ObligationDirection.receivable,
              amountMinor: pkr(1000),
              createdDate: '2026-10-01',
            )
            .state;
        s = s
            .addOpeningObligation(
              obligationId: 'ob_new',
              opId: 'op_2',
              personId: 'p_a',
              direction: ObligationDirection.receivable,
              amountMinor: pkr(2000),
              createdDate: '2026-10-15',
            )
            .state;
        final suggested = s.suggestAllocations(
          personId: 'p_a',
          direction: ObligationDirection.receivable,
          amountMinor: pkr(1500),
        );
        expect(suggested.length, 2);
        expect(suggested[0].obligationId, 'ob_old');
        expect(suggested[0].amountMinor, pkr(1000));
        expect(suggested[1].obligationId, 'ob_new');
        expect(suggested[1].amountMinor, pkr(500));

        s = s
            .recordSettlement(
              opId: 'op_settle',
              personId: 'p_a',
              accountId: 'acc_bank',
              direction: ObligationDirection.receivable,
              amountMinor: pkr(1500),
              effectiveDate: '2026-11-02',
              allocations: suggested,
            )
            .state;
        expect(s.obligations['ob_old']!.isClosed, isTrue);
        expect(s.obligations['ob_new']!.remainingMinor, pkr(1500));
      },
    );

    test('F10 & F17: excess payment split requires confirmation and reverses together', () {
      var s = baseWithBankAndPerson();
      s = s
          .addOpeningObligation(
            obligationId: 'ob_1',
            opId: 'op_1',
            personId: 'p_a',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(1000),
            createdDate: '2026-11-01',
          )
          .state;
      expect(
        () => s.recordSettlement(
          opId: 'op_excess',
          personId: 'p_a',
          accountId: 'acc_bank',
          direction: ObligationDirection.receivable,
          amountMinor: pkr(1200),
          effectiveDate: '2026-11-02',
        ),
        throwsA(
          isA<ExcessConfirmationRequired>()
              .having((e) => e.settledMinor, 'settled', pkr(1000))
              .having((e) => e.excessMinor, 'excess', pkr(200))
              .having(
                (e) => e.oppositeDirection,
                'dir',
                ObligationDirection.payable,
              ),
        ),
      );

      final res = s.recordSettlement(
        opId: 'op_excess',
        personId: 'p_a',
        accountId: 'acc_bank',
        direction: ObligationDirection.receivable,
        amountMinor: pkr(1200),
        effectiveDate: '2026-11-02',
        confirmExcessSplit: true,
        excessObligationId: 'ob_excess_back',
      );
      s = res.state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(11200));
      expect(s.obligations['ob_1']!.isClosed, isTrue);
      expect(
        s.obligations['ob_excess_back']!.direction,
        ObligationDirection.payable,
      );
      expect(s.obligations['ob_excess_back']!.remainingMinor, pkr(200));
      expect(s.computeHomeTotals().netWorthMinor, pkr(11000));

      // Reverse settlement -> reverses bank, ob_1, AND removes ob_excess_back
      s = s
          .reverseEntry(
            opId: 'op_rev',
            entryId: res.createdEntry!.id,
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(10000));
      expect(s.obligations['ob_1']!.remainingMinor, pkr(1000));
      expect(s.obligations.containsKey('ob_excess_back'), isFalse);
      expect(s.computeHomeTotals().netWorthMinor, pkr(11000));
    });

    test('F11-F16 & F18: transfers, income/expense, savings, invest, overdraft, correction', () {
      var s = baseWithBankAndPerson(bankBalance: pkr(10000));
      s = s
          .createAccount(
            accountId: 'acc_cash',
            opId: 'op_cash',
            name: 'Cash',
            kind: AccountKind.cash,
            openingBalanceMinor: BigInt.zero,
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .createAccount(
            accountId: 'acc_sav',
            opId: 'op_sav',
            name: 'Savings',
            kind: AccountKind.savings,
            openingBalanceMinor: BigInt.zero,
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .createAccount(
            accountId: 'acc_inv',
            opId: 'op_inv',
            name: 'Stocks',
            kind: AccountKind.invest,
            openingBalanceMinor: pkr(2000),
            openingDate: '2026-11-01',
          )
          .state;

      // F11: transfer 1,000 bank -> cash
      s = s
          .recordTransfer(
            opId: 'op_f11',
            fromAccountId: 'acc_bank',
            toAccountId: 'acc_cash',
            amountMinor: pkr(1000),
            effectiveDate: '2026-11-02',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(9000));
      expect(s.accounts['acc_cash']!.balanceMinor, pkr(1000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(12000));

      // F12: expense 200, income 500
      s = s
          .recordExpense(
            opId: 'op_f12a',
            accountId: 'acc_bank',
            amountMinor: pkr(200),
            effectiveDate: '2026-11-02',
            categoryId: 'cat_food',
          )
          .state;
      s = s
          .recordIncome(
            opId: 'op_f12b',
            accountId: 'acc_bank',
            amountMinor: pkr(500),
            effectiveDate: '2026-11-02',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(9300));
      expect(s.computeHomeTotals().netWorthMinor, pkr(12300));

      // F13: move 2,000 to savings
      s = s
          .recordTransfer(
            opId: 'op_f13',
            fromAccountId: 'acc_bank',
            toAccountId: 'acc_sav',
            amountMinor: pkr(2000),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(s.accounts['acc_sav']!.balanceMinor, pkr(2000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(12300));

      // F14: invest contribution 1,000
      s = s
          .recordTransfer(
            opId: 'op_f14',
            fromAccountId: 'acc_bank',
            toAccountId: 'acc_inv',
            amountMinor: pkr(1000),
            effectiveDate: '2026-11-04',
          )
          .state;
      expect(s.accounts['acc_inv']!.balanceMinor, pkr(3000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(12300));

      // F15: dated valuation to 3,300
      s = s
          .recordInvestmentValuation(
            opId: 'op_f15',
            accountId: 'acc_inv',
            newTotalValueMinor: pkr(3300),
            effectiveDate: '2026-11-05',
          )
          .state;
      expect(s.accounts['acc_inv']!.balanceMinor, pkr(3300));
      expect(s.computeHomeTotals().netWorthMinor, pkr(12600));

      // F18: balance correction with explanation
      s = s
          .correctAccountBalance(
            opId: 'op_f18',
            accountId: 'acc_bank',
            targetBalanceMinor: pkr(6200),
            effectiveDate: '2026-11-06',
            explanation: 'Bank SMS fee not logged earlier',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(6200));
      expect(s.computeHomeTotals().netWorthMinor, pkr(12500));

      // F16: overdraft bank -500, cash 200, receivable 100
      var s16 = baseWithBankAndPerson(bankBalance: pkr(-500));
      s16 = s16
          .createAccount(
            accountId: 'acc_cash',
            opId: 'op_c16',
            name: 'Cash',
            kind: AccountKind.cash,
            openingBalanceMinor: pkr(200),
            openingDate: '2026-11-01',
          )
          .state;
      s16 = s16
          .addOpeningObligation(
            obligationId: 'ob_16',
            opId: 'op_o16',
            personId: 'p_a',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(100),
            createdDate: '2026-11-01',
          )
          .state;
      final t16 = s16.computeHomeTotals();
      expect(t16.bankAndCashMinor, pkr(-300));
      expect(t16.netWorthMinor, pkr(-200));
      expect(t16.positiveHoldingsTotalMinor, pkr(300));
      expect(t16.negativeAccountsTotalMinor, pkr(500));
    });

    test('F19, F21, F22, F23: ambiguous reversal blocked, recoverable expense, forgiveness, unknown origin', () {
      var s = baseWithBankAndPerson();
      // F21: 1,200 expense with 800 recoverable from A
      final recRes = s.recordRecoverableExpense(
        opId: 'op_f21',
        obligationId: 'ob_rec',
        accountId: 'acc_bank',
        personId: 'p_a',
        totalPaidMinor: pkr(1200),
        recoverableMinor: pkr(800),
        effectiveDate: '2026-11-02',
        categoryId: 'cat_food',
        note: 'Dinner split',
      );
      s = recRes.state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(8800));
      expect(s.obligations['ob_rec']!.remainingMinor, pkr(800));
      expect(s.computeHomeTotals().netWorthMinor, pkr(9600));
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(400));

      // Repay 800 -> no second budget credit
      s = s
          .recordSettlement(
            opId: 'op_f21_repay',
            personId: 'p_a',
            accountId: 'acc_bank',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(800),
            effectiveDate: '2026-11-05',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(9600));
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(400));

      // F19: cannot reverse original recoverable expense after repayment without reversing repayment first
      expect(
        () => s.reverseEntry(
          opId: 'op_f19',
          entryId: recRes.createdEntry!.id,
          effectiveDate: '2026-11-06',
        ),
        throwsA(
          isA<DomainValidationException>().having(
            (e) => e.code,
            'code',
            'ambiguous_reversal',
          ),
        ),
      );

      // F22: forgiveness decreases receivable and net worth without cash movement
      s = s
          .addOpeningObligation(
            obligationId: 'ob_forgive',
            opId: 'op_o22',
            personId: 'p_a',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(1000),
            createdDate: '2026-11-01',
          )
          .state;
      final nwBefore = s.computeHomeTotals().netWorthMinor;
      final cashBefore = s.accounts['acc_bank']!.balanceMinor;
      s = s
          .forgiveObligation(
            opId: 'op_f22',
            obligationId: 'ob_forgive',
            amountMinor: pkr(200),
            effectiveDate: '2026-11-07',
            reason: 'Agreed partial waiver',
          )
          .state;
      expect(s.obligations['ob_forgive']!.remainingMinor, pkr(800));
      expect(s.accounts['acc_bank']!.balanceMinor, cashBefore);
      expect(s.computeHomeTotals().netWorthMinor, nwBefore - pkr(200));

      // F23: unknown-origin opening debt settlement
      s = s
          .recordSettlement(
            opId: 'op_f23',
            personId: 'p_a',
            accountId: 'acc_bank',
            direction: ObligationDirection.receivable,
            amountMinor: pkr(800),
            effectiveDate: '2026-11-08',
          )
          .state;
      expect(s.obligations['ob_forgive']!.isClosed, isTrue);
      expect(s.accounts['acc_bank']!.balanceMinor, cashBefore + pkr(800));
    });
  });

  group('Bills, categories & budgets acceptance B01-B14', () {
    test('B01-B14 end-to-end rules', () {
      var s = LedgerState.withDefaults(currencyCode: 'PKR');
      s = s.upsertPerson(
        const Person(
          id: 'p_a',
          name: 'A',
          avatarColorHex: '#A78BFA',
          avatarSeed: 1,
        ),
      );
      s = s
          .createAccount(
            accountId: 'acc_bank',
            opId: 'op_bank',
            name: 'Bank',
            kind: AccountKind.bank,
            openingBalanceMinor: pkr(10000),
            openingDate: '2026-10-01',
          )
          .state;
      s = s
          .createAccount(
            accountId: 'acc_cash',
            opId: 'op_cash',
            name: 'Cash',
            kind: AccountKind.cash,
            openingBalanceMinor: pkr(2000),
            openingDate: '2026-10-01',
          )
          .state;

      // B01: incur 1,000 unpaid Food bill
      s = s
          .createBill(
            opId: 'op_b01',
            billId: 'bill_1',
            title: 'Grocery bill',
            amountMinor: pkr(1000),
            createdDate: '2026-11-05',
            defaultCategoryId: 'cat_food',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(10000));
      expect(s.computeHomeTotals().youOweMinor, pkr(1000));
      expect(s.computeHomeTotals().netWorthMinor, pkr(11000));
      expect(s.categorySpentForMonth('cat_food', '2026-11'), BigInt.zero);

      // B02: pay 400 in Nov, 600 in Dec -> cash-month recognition, net worth does not double-drop
      s = s
          .payBill(
            opId: 'op_b02a',
            billId: 'bill_1',
            accountId: 'acc_bank',
            amountMinor: pkr(400),
            effectiveDate: '2026-11-15',
          )
          .state;
      s = s
          .payBill(
            opId: 'op_b02b',
            billId: 'bill_1',
            accountId: 'acc_bank',
            amountMinor: pkr(600),
            effectiveDate: '2026-12-03',
          )
          .state;
      expect(s.accounts['acc_bank']!.balanceMinor, pkr(9000));
      expect(s.obligations['bill_1']!.isClosed, isTrue);
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(400));
      expect(s.categorySpentForMonth('cat_food', '2026-12'), pkr(600));
      expect(s.computeHomeTotals().netWorthMinor, pkr(11000));

      // B03, B04, B08, B10, B11: Food limit 1,000 in Nov, over-budget allowed, 80+100 crossing emits 100% only once
      s = s.setBudgetLimit(
        ruleId: 'rule_1',
        categoryId: 'cat_food',
        effectiveMonth: '2026-11',
        limitMinor: pkr(1000),
        applyToFutureMonths: true,
      );
      // B10: already has 400 in Nov, add 700 -> total 1,100 (over 100, crosses 80 & 100 in one save)
      final overRes = s.recordExpense(
        opId: 'op_b03',
        accountId: 'acc_cash',
        amountMinor: pkr(700),
        effectiveDate: '2026-11-20',
        categoryId: 'cat_food',
      );
      s = overRes.state;
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(1100));
      expect(overRes.emittedAlerts.length, 1);
      expect(
        overRes.emittedAlerts.single.level,
        BudgetAlertLevel.hundredPercent,
      );

      // B04: Dec has fresh spending (600) and same 1,000 limit without rollover
      expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-12'), pkr(1000));
      expect(s.categorySpentForMonth('cat_food', '2026-12'), pkr(600));

      // B05: refund 800 in Dec makes Dec Food spending negative (-200) without re-alerting
      final refRes = s.recordRefund(
        opId: 'op_b05',
        accountId: 'acc_bank',
        amountMinor: pkr(800),
        effectiveDate: '2026-12-10',
        categoryId: 'cat_food',
      );
      s = refRes.state;
      expect(s.categorySpentForMonth('cat_food', '2026-12'), pkr(-200));
      expect(refRes.emittedAlerts, isEmpty);

      // B08: change Dec only to 1,500; Jan stays 1,000
      s = s.setBudgetLimit(
        ruleId: 'rule_dec_only',
        categoryId: 'cat_food',
        effectiveMonth: '2026-12',
        limitMinor: pkr(1500),
        applyToFutureMonths: false,
      );
      expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-11'), pkr(1000));
      expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-12'), pkr(1500));
      expect(s.effectiveBudgetLimitForMonth('cat_food', '2027-01'), pkr(1000));

      // B12: changing bill default category does not rewrite earlier bill payments
      s = s.updateBillDefaultCategory(
        billId: 'bill_1',
        categoryId: 'cat_shopping',
      );
      expect(s.categorySpentForMonth('cat_shopping', '2026-11'), BigInt.zero);
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(1100));

      // B12: explicit recategorization updates original historical month
      s = s
          .recategorizeEntry(
            opId: 'op_recat',
            entryId: 'entry_op_b03',
            newCategoryId: 'cat_shopping',
          )
          .state;
      expect(s.categorySpentForMonth('cat_shopping', '2026-11'), pkr(700));
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(400));

      // B09: rename/archive preserves history
      s = s.archiveCategory('cat_shopping', archived: true);
      expect(s.categorySpentForMonth('cat_shopping', '2026-11'), pkr(700));

      // B13: transfers / loan / valuation / correction do not invent category spending
      s = s
          .recordTransfer(
            opId: 'op_t13',
            fromAccountId: 'acc_bank',
            toAccountId: 'acc_cash',
            amountMinor: pkr(500),
            effectiveDate: '2026-11-22',
          )
          .state;
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(400));

      // B14: bank + cash expenses in same category combine once
      s = s
          .recordExpense(
            opId: 'op_b14_bank',
            accountId: 'acc_bank',
            amountMinor: pkr(150),
            effectiveDate: '2026-11-25',
            categoryId: 'cat_food',
          )
          .state;
      s = s
          .recordExpense(
            opId: 'op_b14_cash',
            accountId: 'acc_cash',
            amountMinor: pkr(50),
            effectiveDate: '2026-11-26',
            categoryId: 'cat_food',
          )
          .state;
      expect(s.categorySpentForMonth('cat_food', '2026-11'), pkr(600));
    });
  });
}
