// Review-only probes against the unchanged financial engine.
// Run: dart run tool/review_finance_probe.dart
// Exit 1 means a required invariant was violated; not part of the normal suite.
import 'dart:convert';
import 'dart:io';

import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';

const date = '2026-12-01';
BigInt amount(int value) => BigInt.from(value * 100);

LedgerState base({AccountKind kind = AccountKind.bank, int balance = 1000}) {
  return LedgerState.withDefaults()
      .upsertPerson(
        const Person(
          id: 'p',
          name: 'Synthetic person',
          avatarColorHex: '#A798FF',
          avatarSeed: 1,
        ),
      )
      .createAccount(
        accountId: 'a',
        opId: 'open',
        name: 'Synthetic account',
        kind: kind,
        openingBalanceMinor: amount(balance),
        openingDate: date,
      )
      .state;
}

void main() {
  final results = <Map<String, Object?>>[];
  void check(String id, String requirement, Object? Function() probe) {
    try {
      final observed = probe();
      results.add({
        'id': id,
        'requirement': requirement,
        'status': observed == null ? 'PASS' : 'FAIL',
        'observed': observed,
      });
    } catch (error) {
      results.add({
        'id': id,
        'requirement': requirement,
        'status': 'ERROR',
        'observed': error.toString(),
      });
    }
  }

  check('W01', 'Reversals preserve nonnegative cash', () {
    var s = base(kind: AccountKind.cash, balance: 0);
    s = s
        .recordIncome(
          opId: 'income',
          accountId: 'a',
          amountMinor: amount(100),
          effectiveDate: date,
        )
        .state;
    s = s
        .recordExpense(
          opId: 'spent',
          accountId: 'a',
          amountMinor: amount(100),
          effectiveDate: date,
        )
        .state;
    try {
      s = s
          .reverseEntry(
            opId: 'reverse',
            entryId: 'entry_income',
            effectiveDate: date,
          )
          .state;
    } on DomainValidationException {
      return null;
    }
    return s.accounts['a']!.balanceMinor < BigInt.zero
        ? {'cashMinor': s.accounts['a']!.balanceMinor.toString()}
        : null;
  });

  check('W02', 'A loan can be reversed after its payment is reversed', () {
    var s = base();
    s = s
        .recordNewLoan(
          opId: 'loan',
          obligationId: 'ob',
          personId: 'p',
          accountId: 'a',
          direction: ObligationDirection.receivable,
          amountMinor: amount(200),
          effectiveDate: date,
        )
        .state;
    s = s
        .recordSettlement(
          opId: 'payment',
          personId: 'p',
          accountId: 'a',
          direction: ObligationDirection.receivable,
          amountMinor: amount(50),
          effectiveDate: date,
        )
        .state;
    s = s
        .reverseEntry(
          opId: 'reverse_payment',
          entryId: 'entry_payment',
          effectiveDate: date,
        )
        .state;
    try {
      s = s
          .reverseEntry(
            opId: 'reverse_loan',
            entryId: 'entry_loan',
            effectiveDate: date,
          )
          .state;
    } on DomainValidationException catch (error) {
      return {'blockedBy': error.code, 'message': error.message};
    }
    return s.accounts['a']!.balanceMinor == amount(1000) &&
            !s.obligations.containsKey('ob')
        ? null
        : 'Incorrect restored state';
  });

  check('W03', 'Bill settlements always recognize paid category spending', () {
    var s = base();
    s = s
        .createBill(
          opId: 'bill',
          billId: 'bill',
          title: 'Food bill',
          amountMinor: amount(200),
          createdDate: date,
          personId: 'p',
          defaultCategoryId: 'cat_food',
        )
        .state;
    try {
      s = s
          .recordSettlement(
            opId: 'payment',
            personId: 'p',
            accountId: 'a',
            direction: ObligationDirection.payable,
            amountMinor: amount(100),
            effectiveDate: date,
            allocations: [
              PaymentAllocation(obligationId: 'bill', amountMinor: amount(100)),
            ],
          )
          .state;
    } on DomainValidationException {
      return null; // Generic settlement may safely refuse bills.
    }
    final spent = s.categorySpentForMonth('cat_food', '2026-12');
    return spent == amount(100)
        ? null
        : {
            'cashMinor': s.accounts['a']!.balanceMinor.toString(),
            'billRemainingMinor': s.obligations['bill']!.remainingMinor
                .toString(),
            'foodSpendingMinor': spent.toString(),
          };
  });

  check('W04', 'Duplicate obligation IDs cannot replace financial facts', () {
    var s = base();
    for (var i = 0; i < 2; i++) {
      try {
        s = s
            .recordNewLoan(
              opId: 'loan_$i',
              obligationId: 'same_ob',
              personId: 'p',
              accountId: 'a',
              direction: ObligationDirection.receivable,
              amountMinor: amount(100),
              effectiveDate: date,
            )
            .state;
      } on DomainValidationException {
        return null;
      }
    }
    return s.computeHomeTotals().netWorthMinor == amount(1000)
        ? null
        : {
            'cashMinor': s.accounts['a']!.balanceMinor.toString(),
            'receivableMinor': s.computeHomeTotals().owedToYouMinor.toString(),
            'netWorthMinor': s.computeHomeTotals().netWorthMinor.toString(),
          };
  });

  check('W05', 'Budget months reject invalid calendar months', () {
    try {
      base().setBudgetLimit(
        ruleId: 'invalid',
        categoryId: 'cat_food',
        effectiveMonth: '2026-13',
        limitMinor: amount(100),
        applyToFutureMonths: true,
      );
    } on DomainValidationException {
      return null;
    }
    return 'Accepted 2026-13';
  });

  check('W06', 'A bill category default can be cleared', () {
    var s = base();
    s = s
        .createBill(
          opId: 'bill',
          billId: 'bill',
          title: 'Bill',
          amountMinor: amount(100),
          createdDate: date,
          defaultCategoryId: 'cat_food',
        )
        .state;
    s = s.updateBillDefaultCategory(billId: 'bill', categoryId: null);
    return s.obligations['bill']!.defaultCategoryId;
  });

  check(
    'W07',
    'Investment contributions preserve the last market valuation date',
    () {
      var s = base();
      s = s
          .createAccount(
            accountId: 'invest',
            opId: 'open_invest',
            name: 'Investment',
            kind: AccountKind.invest,
            openingBalanceMinor: amount(100),
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .recordTransfer(
            opId: 'contribute',
            fromAccountId: 'a',
            toAccountId: 'invest',
            amountMinor: amount(100),
            effectiveDate: date,
          )
          .state;
      return s.accounts['invest']!.lastValuationDate == '2026-11-01'
          ? null
          : {'lastValuationDate': s.accounts['invest']!.lastValuationDate};
    },
  );

  stdout.writeln(const JsonEncoder.withIndent('  ').convert(results));
  if (results.any((r) => r['status'] != 'PASS')) exitCode = 1;
}
