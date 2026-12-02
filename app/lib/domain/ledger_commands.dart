import 'dart:convert';

import 'ledger_codec.dart';
import 'ledger_engine.dart';
import 'models.dart';

/// One command interpreter shared by the app, rebase and server engine.
class LedgerCommands {
  static bool requiresCurrency(String kind) => const {
    'create_account',
    'income',
    'expense',
    'refund',
    'recoverable',
    'transfer',
    'lend',
    'borrow',
    'receive',
    'repay',
    'opening_obligation',
    'create_bill',
    'pay_bill',
    'set_budget',
    'reverse_entry',
    'investment_valuation',
    'balance_correction',
    'forgive_obligation',
  }.contains(kind);

  static Map<String, Object?> expectations(
    LedgerState s,
    String kind,
    Map<String, Object?> p,
  ) {
    final expected = <String, Object?>{};
    if (kind == 'upsert_profile') {
      expected['profile'] = s.profile['revision'] ?? 0;
    }
    if (kind == 'forgive_obligation') {
      expected['obligation:${p['obligationId']}'] =
          s.obligations[p['obligationId']]?.revision;
    }
    if (kind == 'edit_bill_category') {
      expected['obligation:${p['billId']}'] =
          s.obligations[p['billId']]?.revision;
    }
    if ({
      'edit_account',
      'investment_valuation',
      'balance_correction',
    }.contains(kind)) {
      final id = (p['id'] ?? p['accountId']) as String?;
      if (s.accounts.containsKey(id)) {
        expected['account:$id'] = s.accounts[id]!.revision;
      }
    }
    if (kind == 'upsert_person' && s.people.containsKey(p['id'])) {
      expected['person:${p['id']}'] = s.people[p['id']]!.revision;
    }
    if (kind == 'edit_category') {
      expected['category:${p['id']}'] = s.categories[p['id']]?.revision;
    }
    if (kind == 'recategorize_entry' || kind == 'archive_entry') {
      final entry = s.entries.where((e) => e.id == p['entryId']).firstOrNull;
      if (entry != null) {
        expected['entry:${entry.id}'] =
            '${entry.isReversed}:${s.effectiveCategoryOf(entry)}:${s.isEntryArchived(entry)}';
      }
    }
    if (kind == 'set_budget' &&
        s.budgetRules.any((b) => b.categoryId == p['categoryId'])) {
      expected['budget:${p['categoryId']}'] = jsonEncode([
        for (final b in s.budgetRules.where(
          (b) => b.categoryId == p['categoryId'],
        ))
          [b.id, '${b.limitMinor}', b.effectiveMonth, b.isSingleMonthOverride],
      ]);
    }
    return expected;
  }

  static LedgerApplyResult apply(
    LedgerState state,
    String op,
    String kind,
    Map<String, dynamic> p,
  ) {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,100}$').hasMatch(op)) {
      throw const FormatException('Invalid operation identity.');
    }
    if (requiresCurrency(kind)) {
      if (p['_currency'] is! String) {
        throw const DomainValidationException(
          'currency_required',
          'Update Hisaab before syncing this financial change.',
        );
      }
      if (p['_currency'] != state.currencyCode) {
        throw DomainValidationException(
          'currency_changed',
          'This change is in ${p['_currency']}, but online records use ${state.currencyCode}. Review it without relabeling amounts.',
        );
      }
    }
    final expected = p['_expected'];
    if ((expected == null && expectations(state, kind, p).isNotEmpty) ||
        (expected != null &&
            jsonEncode(expected) != jsonEncode(expectations(state, kind, p)))) {
      throw const DomainValidationException(
        'stale_edit',
        'This record changed on another device. Review the current record before retrying.',
      );
    }
    var s = state;
    String text(String k) => p[k] as String;
    String? optional(String k) => p[k] as String?;
    BigInt amount(String k) => LedgerCodec.money(p[k]);
    String name(String k, int max) {
      final value = text(k).trim();
      if (value.isEmpty || value.length > max) {
        throw const DomainValidationException(
          'invalid_name',
          'Enter a valid name.',
        );
      }
      return value;
    }

    if (p['correctionEntryId'] != null) {
      s = s
          .reverseEntry(
            opId: op,
            entryId: text('correctionEntryId'),
            effectiveDate: text('date'),
            reason: 'Replaced by a corrected entry',
            reversalId: 'entry_${op}_reversal',
          )
          .state;
    }
    switch (kind) {
      case 'upsert_profile':
        return LedgerApplyResult(
          state: s.updateProfile(
            name: text('name'),
            color: text('color'),
            photo: optional('photo'),
            avatarSeed: p['avatarSeed'] as int? ?? 0,
          ),
        );
      case 'set_currency':
        return LedgerApplyResult(state: s.changeCurrency(text('currencyCode')));
      case 'create_account':
        return s.createAccount(
          accountId: text('id'),
          opId: op,
          name: name('name', 80),
          kind: AccountKind.values.byName(text('kind')),
          openingBalanceMinor: amount('amountMinor'),
          openingDate: text('date'),
        );
      case 'edit_account':
        return LedgerApplyResult(
          state: s.editAccount(
            text('id'),
            name: name('name', 80),
            archived: p['archived'] as bool,
          ),
        );
      case 'upsert_person':
        final id = text('id'), old = s.people[text('id')];
        if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(text('avatarColorHex'))) {
          throw const FormatException('Invalid avatar color.');
        }
        return LedgerApplyResult(
          state: s.upsertPerson(
            Person(
              id: id,
              name: name('name', 80),
              relationship: optional('relationship') ?? '',
              avatarColorHex: text('avatarColorHex'),
              avatarSeed: p['avatarSeed'] as int,
              archived: p['archived'] as bool? ?? false,
              revision: (old?.revision ?? 0) + 1,
              photoPath: p.containsKey('photo')
                  ? optional('photo')
                  : old?.photoPath,
            ),
          ),
        );
      case 'create_category':
        final value = name('name', 40);
        if (s.categories.values.any(
          (c) => c.name.toLowerCase() == value.toLowerCase(),
        )) {
          throw const DomainValidationException(
            'duplicate_category_name',
            'This category already exists.',
          );
        }
        return LedgerApplyResult(
          state: s.upsertCategory(
            SpendingCategory(
              id: 'cat_$op',
              name: value,
              iconKey: 'category',
              colorHex: '#7050E8',
            ),
          ),
        );
      case 'edit_category':
        final c = s.categories[text('id')];
        if (c == null) {
          throw const DomainValidationException(
            'category_not_found',
            'Category not found.',
          );
        }
        final value = name('name', 40);
        if (s.categories.values.any(
          (c) =>
              c.id != text('id') && c.name.toLowerCase() == value.toLowerCase(),
        )) {
          throw const DomainValidationException(
            'duplicate_category_name',
            'This category already exists.',
          );
        }
        return LedgerApplyResult(
          state: s.upsertCategory(
            c.copyWith(
              name: value,
              archived: p['archived'] as bool,
              revision: c.revision + 1,
            ),
          ),
        );
      case 'income':
        return s.recordIncome(
          opId: op,
          accountId: text('accountId'),
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          note: optional('note') ?? '',
        );
      case 'expense':
        return s.recordExpense(
          opId: op,
          accountId: text('accountId'),
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          categoryId: optional('categoryId'),
          note: optional('note') ?? '',
        );
      case 'refund':
        return s.recordRefund(
          opId: op,
          accountId: text('accountId'),
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          categoryId: text('categoryId'),
          note: optional('note') ?? '',
        );
      case 'recoverable':
        return s.recordRecoverableExpense(
          opId: op,
          obligationId: 'ob_$op',
          accountId: text('accountId'),
          personId: text('personId'),
          totalPaidMinor: amount('amountMinor'),
          recoverableMinor: amount('recoverableMinor'),
          effectiveDate: text('date'),
          categoryId: optional('categoryId'),
          dueDate: optional('dueDate'),
          note: optional('note') ?? '',
        );
      case 'transfer':
        return s.recordTransfer(
          opId: op,
          fromAccountId: text('accountId'),
          toAccountId: text('toAccountId'),
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          note: optional('note') ?? '',
        );
      case 'lend':
      case 'borrow':
        return s.recordNewLoan(
          opId: op,
          obligationId: 'ob_$op',
          personId: text('personId'),
          accountId: text('accountId'),
          direction: kind == 'lend'
              ? ObligationDirection.receivable
              : ObligationDirection.payable,
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          dueDate: optional('dueDate'),
          note: optional('note') ?? '',
        );
      case 'receive':
      case 'repay':
        return s.recordSettlement(
          opId: op,
          personId: text('personId'),
          accountId: text('accountId'),
          direction: kind == 'receive'
              ? ObligationDirection.receivable
              : ObligationDirection.payable,
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          allocations: p['allocations'] == null
              ? null
              : [
                  for (final a
                      in (p['allocations'] as List)
                          .cast<Map<String, dynamic>>())
                    PaymentAllocation(
                      obligationId: a['obligationId'] as String,
                      amountMinor: LedgerCodec.money(a['amountMinor']),
                    ),
                ],
          confirmExcessSplit: p['confirmExcess'] as bool? ?? false,
          note: optional('note') ?? '',
        );
      case 'opening_obligation':
        return s.addOpeningObligation(
          obligationId: 'ob_$op',
          opId: op,
          personId: text('personId'),
          direction: ObligationDirection.values.byName(text('direction')),
          amountMinor: amount('amountMinor'),
          createdDate: text('date'),
          dueDate: optional('dueDate'),
          title: optional('note') ?? '',
        );
      case 'create_bill':
        return s.createBill(
          opId: op,
          billId: 'bill_$op',
          title: name('title', 120),
          amountMinor: amount('amountMinor'),
          createdDate: text('date'),
          dueDate: optional('dueDate'),
          defaultCategoryId: optional('categoryId'),
        );
      case 'pay_bill':
        return s.payBill(
          opId: op,
          billId: text('billId'),
          accountId: text('accountId'),
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
        );
      case 'edit_bill_category':
        return LedgerApplyResult(
          state: s.updateBillDefaultCategory(
            billId: text('billId'),
            categoryId: optional('categoryId'),
          ),
        );
      case 'set_budget':
        return LedgerApplyResult(
          state: s.setBudgetLimit(
            ruleId: 'budget_$op',
            categoryId: text('categoryId'),
            effectiveMonth: text('month'),
            limitMinor: amount('limitMinor'),
            applyToFutureMonths: p['futureMonths'] as bool,
          ),
        );
      case 'archive_entry':
        return s.archiveEntry(
          opId: op,
          entryId: text('entryId'),
          archived: p['archived'] as bool,
          date: text('date'),
        );
      case 'recategorize_entry':
        return s.recategorizeEntry(
          opId: op,
          entryId: text('entryId'),
          newCategoryId: text('categoryId'),
        );
      case 'reverse_entry':
        return s.reverseEntry(
          opId: op,
          entryId: text('entryId'),
          effectiveDate: text('date'),
          reason: text('reason'),
        );
      case 'investment_valuation':
        return s.recordInvestmentValuation(
          opId: op,
          accountId: text('accountId'),
          newTotalValueMinor: amount('valueMinor'),
          effectiveDate: text('date'),
          note: optional('note') ?? '',
        );
      case 'balance_correction':
        return s.correctAccountBalance(
          opId: op,
          accountId: text('accountId'),
          targetBalanceMinor: amount('valueMinor'),
          effectiveDate: text('date'),
          explanation: text('explanation'),
        );
      case 'forgive_obligation':
        return s.forgiveObligation(
          opId: op,
          obligationId: text('obligationId'),
          amountMinor: amount('amountMinor'),
          effectiveDate: text('date'),
          reason: text('reason'),
        );
      default:
        throw const DomainValidationException(
          'unsupported_command',
          'Update Hisaab before syncing this change.',
        );
    }
  }
}
