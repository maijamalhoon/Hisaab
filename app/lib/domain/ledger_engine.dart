import 'dart:convert';
import 'dart:typed_data';

import 'models.dart';
import 'money.dart';

class DomainValidationException implements Exception {
  const DomainValidationException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'DomainValidationException($code): $message';
}

/// Thrown when a settlement exceeds remaining obligations without confirmation.
class ExcessConfirmationRequired implements Exception {
  const ExcessConfirmationRequired({
    required this.settledMinor,
    required this.excessMinor,
    required this.oppositeDirection,
  });

  final BigInt settledMinor;
  final BigInt excessMinor;
  final ObligationDirection oppositeDirection;
}

class LedgerApplyResult {
  const LedgerApplyResult({
    required this.state,
    this.createdEntry,
    this.emittedAlerts = const [],
  });

  final LedgerState state;
  final LedgerEntry? createdEntry;
  final List<BudgetAlertEvent> emittedAlerts;
}

/// Pure, immutable financial ledger and projection engine.
///
/// Enforces exact 64-bit integer minor-unit invariants across accounts,
/// obligations, bills, budgets, investments, and reversals.
class LedgerState {
  LedgerState({
    this.currencyCode = 'PKR',
    Map<String, dynamic>? profile,
    Map<String, Account>? accounts,
    Map<String, Person>? people,
    Map<String, Obligation>? obligations,
    Map<String, SpendingCategory>? categories,
    List<BudgetRule>? budgetRules,
    List<LedgerEntry>? entries,
    Set<String>? sentBudgetAlertKeys,
    Map<String, BigInt>? accountOpeningNetWorthBaseline,
    int nextSeq = 1,
  }) : profile = profile ?? const {},
       accounts = accounts ?? const {},
       people = people ?? const {},
       obligations = obligations ?? const {},
       categories = categories ?? const {},
       budgetRules = budgetRules ?? const [],
       entries = entries ?? const [],
       sentBudgetAlertKeys = sentBudgetAlertKeys ?? const {},
       accountOpeningNetWorthBaseline =
           accountOpeningNetWorthBaseline ?? const {},
       // Public nextSeq is retained for database restoration call sites.
       // ignore: prefer_initializing_formals
       _nextSeq = nextSeq;

  final String currencyCode;
  final Map<String, dynamic> profile;
  final Map<String, Account> accounts;
  final Map<String, Person> people;
  final Map<String, Obligation> obligations;
  final Map<String, SpendingCategory> categories;
  final List<BudgetRule> budgetRules;
  final List<LedgerEntry> entries;
  final Set<String> sentBudgetAlertKeys;
  final Map<String, BigInt> accountOpeningNetWorthBaseline;
  final int _nextSeq;

  factory LedgerState.withDefaults({String currencyCode = 'PKR'}) {
    return LedgerState(
      currencyCode: currencyCode,
      categories: {
        'cat_food': const SpendingCategory(
          id: 'cat_food',
          name: 'Food',
          iconKey: 'food',
          colorHex: '#FF8A3D',
          isDefault: true,
        ),
        'cat_shopping': const SpendingCategory(
          id: 'cat_shopping',
          name: 'Shopping',
          iconKey: 'shopping',
          colorHex: '#7C4DFF',
          isDefault: true,
        ),
      },
    );
  }

  LedgerState _copy({
    String? currencyCode,
    Map<String, dynamic>? profile,
    Map<String, Account>? accounts,
    Map<String, Person>? people,
    Map<String, Obligation>? obligations,
    Map<String, SpendingCategory>? categories,
    List<BudgetRule>? budgetRules,
    List<LedgerEntry>? entries,
    Set<String>? sentBudgetAlertKeys,
    Map<String, BigInt>? accountOpeningNetWorthBaseline,
    int? nextSeq,
  }) {
    return LedgerState(
      currencyCode: currencyCode ?? this.currencyCode,
      profile: profile ?? this.profile,
      accounts: accounts ?? this.accounts,
      people: people ?? this.people,
      obligations: obligations ?? this.obligations,
      categories: categories ?? this.categories,
      budgetRules: budgetRules ?? this.budgetRules,
      entries: entries ?? this.entries,
      sentBudgetAlertKeys: sentBudgetAlertKeys ?? this.sentBudgetAlertKeys,
      accountOpeningNetWorthBaseline:
          accountOpeningNetWorthBaseline ?? this.accountOpeningNetWorthBaseline,
      nextSeq: nextSeq ?? _nextSeq,
    );
  }

  bool get hasFinancialRecords =>
      accounts.isNotEmpty || obligations.isNotEmpty || entries.isNotEmpty;

  LedgerState changeCurrency(String nextCode) {
    if (!CurrencySpec.supported.any(
      (spec) => spec.code == nextCode.toUpperCase(),
    )) {
      throw const DomainValidationException(
        'unsupported_currency',
        'Choose a supported currency.',
      );
    }
    if (hasFinancialRecords && nextCode.toUpperCase() != currencyCode) {
      throw const DomainValidationException(
        'currency_locked',
        'Currency cannot be changed once financial records exist.',
      );
    }
    return _copy(currencyCode: nextCode.toUpperCase());
  }

  static void _validateIsoDate(String date) {
    final parsed = DateTime.tryParse(date);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        parsed == null ||
        parsed.toIso8601String().substring(0, 10) != date) {
      throw DomainValidationException(
        'invalid_date',
        'Date "$date" must be YYYY-MM-DD.',
      );
    }
  }

  static String monthKeyOf(String isoDate) {
    _validateIsoDate(isoDate);
    return isoDate.substring(0, 7);
  }

  void _requireFinitePositive(BigInt amount, String label) {
    if (amount <= BigInt.zero) {
      throw DomainValidationException(
        'amount_must_be_positive',
        '$label must be greater than zero.',
      );
    }
    if (amount > kMaxInt64) {
      throw DomainValidationException(
        'amount_out_of_range',
        '$label exceeds supported 64-bit integer range.',
      );
    }
  }

  void _requireInt64Range(BigInt amount, String label) {
    if (amount < kMinInt64 || amount > kMaxInt64) {
      throw DomainValidationException(
        'amount_out_of_range',
        '$label exceeds supported 64-bit integer range.',
      );
    }
  }

  bool _hasLaterAccountActivity(String accountId, String date) => entries.any(
    (e) =>
        !e.isReversed &&
        (e.accountId == accountId || e.counterAccountId == accountId) &&
        e.effectiveDate.compareTo(date) > 0,
  );

  Account _requireActiveAccount(String accountId, String effectiveDate) {
    final acc = accounts[accountId];
    if (acc == null) {
      throw const DomainValidationException(
        'account_not_found',
        'Selected account does not exist.',
      );
    }
    if (acc.archived) {
      throw DomainValidationException(
        'account_archived',
        '${acc.name} is archived. Unarchive it before recording new movements.',
      );
    }
    if (effectiveDate.compareTo(acc.openingDate) < 0) {
      throw DomainValidationException(
        'date_before_account_opening',
        'Date $effectiveDate is before ${acc.name} opening date (${acc.openingDate}). '
            'Update the date or adjust the account opening date.',
      );
    }
    return acc;
  }

  Person _requireActivePerson(String personId) {
    final p = people[personId];
    if (p == null) {
      throw const DomainValidationException(
        'person_not_found',
        'Selected person does not exist.',
      );
    }
    if (p.archived) {
      throw DomainValidationException(
        'person_archived',
        '${p.name} is archived. Restore them before recording new entries.',
      );
    }
    return p;
  }

  void _requireNewObligationId(String id) {
    if (obligations.containsKey(id)) {
      throw const DomainValidationException(
        'duplicate_obligation',
        'This obligation already exists. Correct the existing record instead.',
      );
    }
  }

  static void validatePhoto(String? photo) {
    if (photo == null || photo.isEmpty) return;
    const prefix = 'data:image;base64,';
    if (!photo.startsWith(prefix) || photo.length > 100000) {
      throw const DomainValidationException(
        'invalid_photo',
        'Choose a smaller photo.',
      );
    }
    try {
      final bytes = base64Decode(photo.substring(prefix.length));
      if (bytes.length < 24 ||
          ![
            137,
            80,
            78,
            71,
            13,
            10,
            26,
            10,
          ].asMap().entries.every((e) => bytes[e.key] == e.value)) {
        throw const FormatException();
      }
      final header = ByteData.sublistView(bytes);
      if (header.getUint32(16) > 128 ||
          header.getUint32(20) > 128 ||
          header.getUint32(16) < 1 ||
          header.getUint32(20) < 1) {
        throw const FormatException();
      }
    } catch (_) {
      throw const DomainValidationException(
        'invalid_photo',
        'Choose a valid profile photo.',
      );
    }
  }

  LedgerState updateProfile({
    required String name,
    required String color,
    String? photo,
    int avatarSeed = 0,
  }) {
    if (avatarSeed < 0 ||
        avatarSeed > 1000000 ||
        name.trim().length > 80 ||
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color)) {
      throw const DomainValidationException(
        'invalid_profile',
        'Check your name and avatar color.',
      );
    }
    validatePhoto(photo);
    return _copy(
      profile: {
        'name': name.trim(),
        'color': color,
        'photo': photo,
        'avatarSeed': avatarSeed,
        'revision': ((profile['revision'] as int?) ?? 0) + 1,
      },
    );
  }

  LedgerState editAccount(
    String accountId, {
    required String name,
    required bool archived,
  }) {
    final account = accounts[accountId];
    if (account == null) {
      throw const DomainValidationException(
        'account_not_found',
        'Account not found.',
      );
    }
    if (name.trim().isEmpty || name.trim().length > 80) {
      throw const DomainValidationException(
        'invalid_name',
        'Use a name of 1 to 80 characters.',
      );
    }
    return _copy(
      accounts: {
        ...accounts,
        accountId: account.copyWith(
          name: name.trim(),
          archived: archived,
          revision: account.revision + 1,
        ),
      },
    );
  }

  LedgerState upsertPerson(Person person) {
    if (person.name.trim().length > 80 || person.relationship.length > 80) {
      throw const DomainValidationException(
        'invalid_person',
        'Use up to 80 characters for names and relationships.',
      );
    }
    validatePhoto(person.photoPath);
    if (person.name.trim().isEmpty) {
      throw const DomainValidationException(
        'person_name_required',
        'Enter a name for this person.',
      );
    }
    final next = Map<String, Person>.from(people);
    next[person.id] = person;
    return _copy(people: next);
  }

  LedgerState archivePerson(String personId, {required bool archived}) {
    final existing = people[personId];
    if (existing == null) {
      throw const DomainValidationException(
        'person_not_found',
        'Person not found.',
      );
    }
    final next = Map<String, Person>.from(people);
    next[personId] = existing.copyWith(
      archived: archived,
      revision: existing.revision + 1,
    );
    return _copy(people: next);
  }

  LedgerState upsertCategory(SpendingCategory category) {
    if (category.name.trim().isEmpty) {
      throw const DomainValidationException(
        'category_name_required',
        'Enter a category name.',
      );
    }
    final next = Map<String, SpendingCategory>.from(categories);
    next[category.id] = category;
    return _copy(categories: next);
  }

  LedgerState archiveCategory(String categoryId, {required bool archived}) {
    final existing = categories[categoryId];
    if (existing == null) {
      throw const DomainValidationException(
        'category_not_found',
        'Category not found.',
      );
    }
    final next = Map<String, SpendingCategory>.from(categories);
    next[categoryId] = existing.copyWith(
      archived: archived,
      revision: existing.revision + 1,
    );
    return _copy(categories: next);
  }

  /// Sets a monthly budget limit either for [effectiveMonth] only or for
  /// [effectiveMonth] and all future months without altering prior months.
  LedgerState setBudgetLimit({
    required String ruleId,
    required String categoryId,
    required String effectiveMonth,
    required BigInt limitMinor,
    required bool applyToFutureMonths,
  }) {
    if (!RegExp(r'^\d{4}-\d{2}$').hasMatch(effectiveMonth) ||
        int.parse(effectiveMonth.substring(5)) < 1 ||
        int.parse(effectiveMonth.substring(5)) > 12) {
      throw DomainValidationException(
        'invalid_month',
        'Month "$effectiveMonth" must be YYYY-MM.',
      );
    }
    if (!categories.containsKey(categoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    _requireFinitePositive(limitMinor, 'Budget limit');

    final updatedRules = List<BudgetRule>.from(budgetRules);
    updatedRules.removeWhere(
      (r) =>
          r.categoryId == categoryId &&
          r.effectiveMonth == effectiveMonth &&
          (applyToFutureMonths || r.isSingleMonthOverride),
    );
    updatedRules.add(
      BudgetRule(
        id: ruleId,
        categoryId: categoryId,
        effectiveMonth: effectiveMonth,
        limitMinor: limitMinor,
        isSingleMonthOverride: !applyToFutureMonths,
      ),
    );
    return _copy(budgetRules: updatedRules);
  }

  BigInt? effectiveBudgetLimitForMonth(String categoryId, String monthKey) {
    final singleOverride = budgetRules.where(
      (r) =>
          r.categoryId == categoryId &&
          r.isSingleMonthOverride &&
          r.effectiveMonth == monthKey,
    );
    if (singleOverride.isNotEmpty) {
      return singleOverride.last.limitMinor;
    }

    final futureRules =
        budgetRules
            .where(
              (r) =>
                  r.categoryId == categoryId &&
                  !r.isSingleMonthOverride &&
                  r.effectiveMonth.compareTo(monthKey) <= 0,
            )
            .toList()
          ..sort((a, b) => a.effectiveMonth.compareTo(b.effectiveMonth));
    if (futureRules.isEmpty) return null;
    return futureRules.last.limitMinor;
  }

  LedgerApplyResult createAccount({
    required String accountId,
    required String opId,
    required String name,
    required AccountKind kind,
    required BigInt openingBalanceMinor,
    required String openingDate,
    String note = '',
  }) {
    _validateIsoDate(openingDate);
    if (name.trim().isEmpty) {
      throw const DomainValidationException(
        'account_name_required',
        'Enter an account name.',
      );
    }
    if (accounts.containsKey(accountId)) {
      throw const DomainValidationException(
        'duplicate_account',
        'Account ID already exists.',
      );
    }
    _requireInt64Range(openingBalanceMinor, 'Opening balance');
    if (openingBalanceMinor < BigInt.zero && kind != AccountKind.bank) {
      throw const DomainValidationException(
        'negative_balance_not_allowed',
        'Only bank accounts can start with a negative balance.',
      );
    }

    final acc = Account(
      id: accountId,
      name: name.trim(),
      kind: kind,
      balanceMinor: openingBalanceMinor,
      openingDate: openingDate,
      lastValuationDate: kind == AccountKind.invest ? openingDate : null,
    );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.openingAccount,
      effectiveDate: openingDate,
      amountMinor: openingBalanceMinor,
      accountId: accountId,
      netWorthDeltaMinor: openingBalanceMinor,
      note: note,
      seq: _nextSeq,
    );

    final nextAccounts = Map<String, Account>.from(accounts)..[accountId] = acc;
    final nextEntries = List<LedgerEntry>.from(entries)..add(entry);
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        entries: nextEntries,
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Records an existing opening obligation without inventing cash movement.
  LedgerApplyResult addOpeningObligation({
    required String obligationId,
    required String opId,
    required String personId,
    required ObligationDirection direction,
    required BigInt amountMinor,
    required String createdDate,
    String? dueDate,
    String title = '',
    String note = '',
  }) {
    _requireNewObligationId(obligationId);
    _validateIsoDate(createdDate);
    if (dueDate != null) _validateIsoDate(dueDate);
    _requireActivePerson(personId);
    _requireFinitePositive(amountMinor, 'Opening obligation amount');

    final ob = Obligation(
      id: obligationId,
      personId: personId,
      title: title.trim(),
      direction: direction,
      origin: ObligationOrigin.openingBalance,
      originalMinor: amountMinor,
      remainingMinor: amountMinor,
      createdDate: createdDate,
      dueDate: dueDate,
      createdSeq: _nextSeq,
    );
    final nwDelta = direction == ObligationDirection.receivable
        ? amountMinor
        : -amountMinor;
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.openingObligation,
      effectiveDate: createdDate,
      amountMinor: amountMinor,
      personId: personId,
      obligationId: obligationId,
      netWorthDeltaMinor: nwDelta,
      note: note,
      seq: _nextSeq,
    );
    final nextObs = Map<String, Obligation>.from(obligations)
      ..[obligationId] = ob;
    final nextEntries = List<LedgerEntry>.from(entries)..add(entry);
    return LedgerApplyResult(
      state: _copy(
        obligations: nextObs,
        entries: nextEntries,
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  LedgerApplyResult recordIncome({
    required String opId,
    required String accountId,
    required BigInt amountMinor,
    required String effectiveDate,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Income amount');
    final acc = _requireActiveAccount(accountId, effectiveDate);
    final nextBal = acc.balanceMinor + amountMinor;
    _requireInt64Range(nextBal, 'Account balance');

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.income,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      netWorthDeltaMinor: amountMinor,
      note: note,
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  LedgerApplyResult recordExpense({
    required String opId,
    required String accountId,
    required BigInt amountMinor,
    required String effectiveDate,
    String? categoryId,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Expense amount');
    final acc = _requireActiveAccount(accountId, effectiveDate);
    if (categoryId != null && !categories.containsKey(categoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    final nextBal = acc.balanceMinor - amountMinor;
    _requireAccountBalanceAllowed(acc.kind, nextBal);

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.expense,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      categoryId: categoryId,
      ownCostMinor: amountMinor,
      netWorthDeltaMinor: -amountMinor,
      note: note,
      seq: _nextSeq,
    );
    final nextState = _copy(
      accounts: nextAccounts,
      entries: List<LedgerEntry>.from(entries)..add(entry),
      nextSeq: _nextSeq + 1,
    );
    return nextState._withBudgetAlertsForMutation(
      entry: entry,
      categoryId: categoryId,
      monthKey: monthKeyOf(effectiveDate),
    );
  }

  /// Pays an expense where [recoverableMinor] is owed back by [personId].
  /// Account moves [totalPaidMinor] once; user's own spending is `total - recoverable`.
  LedgerApplyResult recordRecoverableExpense({
    required String opId,
    required String obligationId,
    required String accountId,
    required String personId,
    required BigInt totalPaidMinor,
    required BigInt recoverableMinor,
    required String effectiveDate,
    String? categoryId,
    String? dueDate,
    String note = '',
  }) {
    _requireNewObligationId(obligationId);
    _validateIsoDate(effectiveDate);
    if (dueDate != null) _validateIsoDate(dueDate);
    _requireFinitePositive(totalPaidMinor, 'Total expense');
    _requireFinitePositive(recoverableMinor, 'Recoverable share');
    if (recoverableMinor > totalPaidMinor) {
      throw const DomainValidationException(
        'recoverable_exceeds_total',
        'Recoverable amount cannot exceed total payment.',
      );
    }
    final acc = _requireActiveAccount(accountId, effectiveDate);
    _requireActivePerson(personId);
    if (categoryId != null && !categories.containsKey(categoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    final nextBal = acc.balanceMinor - totalPaidMinor;
    _requireAccountBalanceAllowed(acc.kind, nextBal);

    final ownCost = totalPaidMinor - recoverableMinor;
    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );
    final ob = Obligation(
      id: obligationId,
      personId: personId,
      title: note.trim().isEmpty ? 'Shared expense' : note.trim(),
      direction: ObligationDirection.receivable,
      origin: ObligationOrigin.recoverableExpense,
      originalMinor: recoverableMinor,
      remainingMinor: recoverableMinor,
      createdDate: effectiveDate,
      dueDate: dueDate,
      createdSeq: _nextSeq,
    );
    final nextObs = Map<String, Obligation>.from(obligations)
      ..[obligationId] = ob;
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.recoverableExpense,
      effectiveDate: effectiveDate,
      amountMinor: totalPaidMinor,
      accountId: accountId,
      personId: personId,
      categoryId: categoryId,
      obligationId: obligationId,
      ownCostMinor: ownCost,
      recoverableMinor: recoverableMinor,
      netWorthDeltaMinor: -ownCost,
      note: note,
      seq: _nextSeq,
    );
    final nextState = _copy(
      accounts: nextAccounts,
      obligations: nextObs,
      entries: List<LedgerEntry>.from(entries)..add(entry),
      nextSeq: _nextSeq + 1,
    );
    return nextState._withBudgetAlertsForMutation(
      entry: entry,
      categoryId: categoryId,
      monthKey: monthKeyOf(effectiveDate),
    );
  }

  /// Records a merchant refund into [accountId], reducing [categoryId] spending
  /// in the refund's arrival month without counting as earned income.
  LedgerApplyResult recordRefund({
    required String opId,
    required String accountId,
    required BigInt amountMinor,
    required String effectiveDate,
    required String categoryId,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Refund amount');
    final acc = _requireActiveAccount(accountId, effectiveDate);
    if (!categories.containsKey(categoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    final nextBal = acc.balanceMinor + amountMinor;
    _requireInt64Range(nextBal, 'Account balance');

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.refund,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      categoryId: categoryId,
      ownCostMinor: -amountMinor,
      netWorthDeltaMinor: amountMinor,
      note: note,
      seq: _nextSeq,
    );
    // Refunds never emit budget alerts.
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  LedgerApplyResult recordTransfer({
    required String opId,
    required String fromAccountId,
    required String toAccountId,
    required BigInt amountMinor,
    required String effectiveDate,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Transfer amount');
    if (fromAccountId == toAccountId) {
      throw const DomainValidationException(
        'same_account_transfer',
        'Choose two different accounts for a transfer.',
      );
    }
    final fromAcc = _requireActiveAccount(fromAccountId, effectiveDate);
    final toAcc = _requireActiveAccount(toAccountId, effectiveDate);

    final nextFromBal = fromAcc.balanceMinor - amountMinor;
    _requireAccountBalanceAllowed(fromAcc.kind, nextFromBal);
    final nextToBal = toAcc.balanceMinor + amountMinor;
    _requireInt64Range(nextToBal, 'Destination balance');

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[fromAccountId] = fromAcc.copyWith(
        balanceMinor: nextFromBal,
        revision: fromAcc.revision + 1,
      )
      ..[toAccountId] = toAcc.copyWith(
        balanceMinor: nextToBal,
        revision: toAcc.revision + 1,
        lastValuationDate: toAcc.lastValuationDate,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.transfer,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: fromAccountId,
      counterAccountId: toAccountId,
      netWorthDeltaMinor: BigInt.zero,
      note: note,
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Records a new loan (user lends from [accountId] or borrows into [accountId]).
  LedgerApplyResult recordNewLoan({
    required String opId,
    required String obligationId,
    required String personId,
    required String accountId,
    required ObligationDirection direction,
    required BigInt amountMinor,
    required String effectiveDate,
    String? dueDate,
    String note = '',
  }) {
    _requireNewObligationId(obligationId);
    _validateIsoDate(effectiveDate);
    if (dueDate != null) _validateIsoDate(dueDate);
    _requireFinitePositive(amountMinor, 'Loan amount');
    _requireActivePerson(personId);
    final acc = _requireActiveAccount(accountId, effectiveDate);

    final accountDelta = direction == ObligationDirection.receivable
        ? -amountMinor
        : amountMinor;
    final nextBal = acc.balanceMinor + accountDelta;
    _requireAccountBalanceAllowed(acc.kind, nextBal);

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );
    final ob = Obligation(
      id: obligationId,
      personId: personId,
      title: note.trim(),
      direction: direction,
      origin: ObligationOrigin.newLoan,
      originalMinor: amountMinor,
      remainingMinor: amountMinor,
      createdDate: effectiveDate,
      dueDate: dueDate,
      createdSeq: _nextSeq,
    );
    final nextObs = Map<String, Obligation>.from(obligations)
      ..[obligationId] = ob;
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: direction == ObligationDirection.receivable
          ? LedgerEntryKind.lend
          : LedgerEntryKind.borrow,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      personId: personId,
      obligationId: obligationId,
      netWorthDeltaMinor: BigInt.zero,
      note: note,
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        obligations: nextObs,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Suggests oldest-recorded same-direction obligations first for a settlement.
  List<PaymentAllocation> suggestAllocations({
    required String personId,
    required ObligationDirection direction,
    required BigInt amountMinor,
    String? preferredObligationId,
  }) {
    final open = obligations.values
        .where(
          (o) =>
              o.personId == personId &&
              o.direction == direction &&
              !o.isBill &&
              o.remainingMinor > BigInt.zero,
        )
        .toList();

    open.sort((a, b) {
      if (preferredObligationId != null) {
        if (a.id == preferredObligationId) return -1;
        if (b.id == preferredObligationId) return 1;
      }
      final seqCmp = a.createdSeq.compareTo(b.createdSeq);
      if (seqCmp != 0) return seqCmp;
      return a.createdDate.compareTo(b.createdDate);
    });

    var remaining = amountMinor;
    final result = <PaymentAllocation>[];
    for (final ob in open) {
      if (remaining <= BigInt.zero) break;
      final take = remaining < ob.remainingMinor
          ? remaining
          : ob.remainingMinor;
      result.add(PaymentAllocation(obligationId: ob.id, amountMinor: take));
      remaining -= take;
    }
    return result;
  }

  /// Settles one or more same-direction obligations for [personId].
  ///
  /// When [amountMinor] exceeds total remaining same-direction obligations (or
  /// total selected allocations), throws [ExcessConfirmationRequired] unless
  /// [confirmExcessSplit] is true and [excessObligationId] is supplied.
  LedgerApplyResult recordSettlement({
    required String opId,
    required String personId,
    required String accountId,
    required ObligationDirection direction,
    required BigInt amountMinor,
    required String effectiveDate,
    List<PaymentAllocation>? allocations,
    bool confirmExcessSplit = false,
    String? excessObligationId,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Payment amount');
    _requireActivePerson(personId);
    final acc = _requireActiveAccount(accountId, effectiveDate);

    final chosen =
        (allocations ??
                suggestAllocations(
                  personId: personId,
                  direction: direction,
                  amountMinor: amountMinor,
                ))
            .where((a) => a.amountMinor > BigInt.zero)
            .toList();

    if (chosen.isEmpty) {
      throw const DomainValidationException(
        'no_open_obligations',
        'No open obligations selected to settle.',
      );
    }

    var allocatedTotal = BigInt.zero;
    final nextObs = Map<String, Obligation>.from(obligations);
    final seen = <String>{};
    for (final alloc in chosen) {
      if (!seen.add(alloc.obligationId)) {
        throw const DomainValidationException(
          'duplicate_allocation',
          'Each obligation can appear only once in a settlement.',
        );
      }
      final ob = nextObs[alloc.obligationId];
      if (ob == null ||
          ob.isBill ||
          ob.personId != personId ||
          ob.direction != direction) {
        throw const DomainValidationException(
          'invalid_allocation_target',
          'Allocation target does not match the selected person and direction.',
        );
      }
      if (alloc.amountMinor > ob.remainingMinor) {
        throw const DomainValidationException(
          'allocation_exceeds_remaining',
          'Allocation exceeds remaining balance on an obligation.',
        );
      }
      allocatedTotal += alloc.amountMinor;
      nextObs[ob.id] = ob.copyWith(
        remainingMinor: ob.remainingMinor - alloc.amountMinor,
        revision: ob.revision + 1,
      );
    }

    if (allocatedTotal > amountMinor) {
      throw const DomainValidationException(
        'allocations_exceed_payment',
        'Total allocations cannot exceed payment amount.',
      );
    }

    final excess = amountMinor - allocatedTotal;
    final oppositeDirection = direction == ObligationDirection.receivable
        ? ObligationDirection.payable
        : ObligationDirection.receivable;

    if (excess > BigInt.zero && !confirmExcessSplit) {
      throw ExcessConfirmationRequired(
        settledMinor: allocatedTotal,
        excessMinor: excess,
        oppositeDirection: oppositeDirection,
      );
    }

    String? createdExcessId;
    if (excess > BigInt.zero) {
      createdExcessId = excessObligationId ?? 'excess_$opId';
      _requireNewObligationId(createdExcessId);
      nextObs[createdExcessId] = Obligation(
        id: createdExcessId,
        personId: personId,
        title: note.trim().isEmpty ? 'Excess payment balance' : note.trim(),
        direction: oppositeDirection,
        origin: ObligationOrigin.excessSplit,
        originalMinor: excess,
        remainingMinor: excess,
        createdDate: effectiveDate,
        createdSeq: _nextSeq,
      );
    }

    // Receiving settles a receivable -> account increases; paying settles payable -> account decreases.
    final accountDelta = direction == ObligationDirection.receivable
        ? amountMinor
        : -amountMinor;
    final nextBal = acc.balanceMinor + accountDelta;
    _requireAccountBalanceAllowed(acc.kind, nextBal);

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );

    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.settlement,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      personId: personId,
      obligationId: chosen.length == 1 ? chosen.first.obligationId : null,
      excessObligationId: createdExcessId,
      allocations: chosen,
      netWorthDeltaMinor: BigInt.zero,
      note: note,
      seq: _nextSeq,
    );

    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        obligations: nextObs,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Creates a simple one-time unpaid personal bill.
  /// Adds liability and reduces net worth without moving cash or budget spending.
  LedgerApplyResult createBill({
    required String opId,
    required String billId,
    required String title,
    required BigInt amountMinor,
    required String createdDate,
    String? dueDate,
    String? defaultCategoryId,
    String? personId,
    String note = '',
  }) {
    _requireNewObligationId(billId);
    _validateIsoDate(createdDate);
    if (dueDate != null) _validateIsoDate(dueDate);
    _requireFinitePositive(amountMinor, 'Bill amount');
    if (title.trim().isEmpty) {
      throw const DomainValidationException(
        'bill_title_required',
        'Enter a bill title.',
      );
    }
    if (defaultCategoryId != null &&
        !categories.containsKey(defaultCategoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    if (personId != null) _requireActivePerson(personId);

    final bill = Obligation(
      id: billId,
      personId: personId,
      title: title.trim(),
      direction: ObligationDirection.payable,
      origin: ObligationOrigin.unpaidBill,
      originalMinor: amountMinor,
      remainingMinor: amountMinor,
      createdDate: createdDate,
      dueDate: dueDate,
      defaultCategoryId: defaultCategoryId,
      createdSeq: _nextSeq,
    );
    final nextObs = Map<String, Obligation>.from(obligations)..[billId] = bill;
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.billCreated,
      effectiveDate: createdDate,
      amountMinor: amountMinor,
      personId: personId,
      obligationId: billId,
      categoryId: defaultCategoryId,
      netWorthDeltaMinor: -amountMinor,
      note: note.isEmpty ? title.trim() : note,
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        obligations: nextObs,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Pays part or all of an unpaid personal bill.
  /// Recognizes category spending in [effectiveDate]'s month without reducing
  /// net worth a second time.
  LedgerApplyResult payBill({
    required String opId,
    required String billId,
    required String accountId,
    required BigInt amountMinor,
    required String effectiveDate,
    String? categoryIdOverride,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Bill payment');
    final bill = obligations[billId];
    if (bill == null || !bill.isBill) {
      throw const DomainValidationException(
        'bill_not_found',
        'Bill does not exist.',
      );
    }
    if (effectiveDate.compareTo(bill.createdDate) < 0) {
      throw const DomainValidationException(
        'payment_before_bill',
        'The payment date cannot be before the bill was added.',
      );
    }
    if (amountMinor > bill.remainingMinor) {
      throw const DomainValidationException(
        'bill_payment_exceeds_remaining',
        'Payment cannot exceed remaining bill amount.',
      );
    }
    final acc = _requireActiveAccount(accountId, effectiveDate);
    final effectiveCategory = categoryIdOverride ?? bill.defaultCategoryId;
    if (effectiveCategory != null &&
        !categories.containsKey(effectiveCategory)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    final nextBal = acc.balanceMinor - amountMinor;
    _requireAccountBalanceAllowed(acc.kind, nextBal);

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: nextBal,
        revision: acc.revision + 1,
      );
    final nextObs = Map<String, Obligation>.from(obligations)
      ..[billId] = bill.copyWith(
        remainingMinor: bill.remainingMinor - amountMinor,
        revision: bill.revision + 1,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.billPayment,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      personId: bill.personId,
      obligationId: billId,
      categoryId: effectiveCategory,
      allocations: [
        PaymentAllocation(obligationId: billId, amountMinor: amountMinor),
      ],
      ownCostMinor: amountMinor,
      netWorthDeltaMinor: BigInt.zero,
      note: note,
      seq: _nextSeq,
    );
    final nextState = _copy(
      accounts: nextAccounts,
      obligations: nextObs,
      entries: List<LedgerEntry>.from(entries)..add(entry),
      nextSeq: _nextSeq + 1,
    );
    return nextState._withBudgetAlertsForMutation(
      entry: entry,
      categoryId: effectiveCategory,
      monthKey: monthKeyOf(effectiveDate),
    );
  }

  /// Updates a bill's future default category without altering earlier payments.
  LedgerState updateBillDefaultCategory({
    required String billId,
    required String? categoryId,
  }) {
    final bill = obligations[billId];
    if (bill == null || !bill.isBill) {
      throw const DomainValidationException(
        'bill_not_found',
        'Bill does not exist.',
      );
    }
    if (categoryId != null && !categories.containsKey(categoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    final nextObs = Map<String, Obligation>.from(obligations)
      ..[billId] = bill.copyWith(
        defaultCategoryId: categoryId,
        clearDefaultCategory: categoryId == null,
        revision: bill.revision + 1,
      );
    return _copy(obligations: nextObs);
  }

  /// Explicitly recategorizes an ordinary expense or recoverable expense in its
  /// original effective month.
  LedgerApplyResult recategorizeEntry({
    required String opId,
    required String entryId,
    required String newCategoryId,
  }) {
    if (!categories.containsKey(newCategoryId)) {
      throw const DomainValidationException(
        'category_not_found',
        'Category does not exist.',
      );
    }
    final idx = entries.indexWhere((e) => e.id == entryId);
    if (idx < 0) {
      throw const DomainValidationException(
        'entry_not_found',
        'Entry does not exist.',
      );
    }
    final target = entries[idx];
    if (target.isReversed) {
      throw const DomainValidationException(
        'entry_already_reversed',
        'Cannot recategorize a reversed entry.',
      );
    }
    if (target.kind != LedgerEntryKind.expense &&
        target.kind != LedgerEntryKind.recoverableExpense &&
        target.kind != LedgerEntryKind.billPayment &&
        target.kind != LedgerEntryKind.refund) {
      throw const DomainValidationException(
        'invalid_recategorize_target',
        'Only spending entries can be recategorized.',
      );
    }
    final updated = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.recategorization,
      effectiveDate: target.effectiveDate,
      amountMinor: BigInt.zero,
      accountId: target.accountId,
      personId: target.personId,
      categoryId: newCategoryId,
      reversedEntryId: target.id,
      note:
          'Category: ${categories[effectiveCategoryOf(target)]?.name ?? "Uncategorized"} to ${categories[newCategoryId]!.name}',
      seq: _nextSeq,
    );
    final nextState = _copy(
      entries: [...entries, updated],
      nextSeq: _nextSeq + 1,
    );
    if (target.kind == LedgerEntryKind.refund) {
      return LedgerApplyResult(state: nextState, createdEntry: updated);
    }
    return nextState._withBudgetAlertsForMutation(
      entry: updated,
      categoryId: newCategoryId,
      monthKey: monthKeyOf(updated.effectiveDate),
    );
  }

  /// Noncash write-off / forgiveness of part or all of an obligation.
  LedgerApplyResult forgiveObligation({
    required String opId,
    required String obligationId,
    required BigInt amountMinor,
    required String effectiveDate,
    required String reason,
  }) {
    _validateIsoDate(effectiveDate);
    _requireFinitePositive(amountMinor, 'Forgiveness amount');
    if (reason.trim().isEmpty) {
      throw const DomainValidationException(
        'reason_required',
        'Explain why this amount is being written off.',
      );
    }
    final ob = obligations[obligationId];
    if (ob == null) {
      throw const DomainValidationException(
        'obligation_not_found',
        'Obligation not found.',
      );
    }
    if (amountMinor > ob.remainingMinor) {
      throw const DomainValidationException(
        'forgiveness_exceeds_remaining',
        'Cannot forgive more than remaining obligation.',
      );
    }
    final nextObs = Map<String, Obligation>.from(obligations)
      ..[obligationId] = ob.copyWith(
        remainingMinor: ob.remainingMinor - amountMinor,
        revision: ob.revision + 1,
      );
    final nwDelta = ob.direction == ObligationDirection.receivable
        ? -amountMinor
        : amountMinor;
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.forgiveness,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      personId: ob.personId,
      obligationId: obligationId,
      netWorthDeltaMinor: nwDelta,
      note: reason.trim(),
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        obligations: nextObs,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Supplies a dated total valuation for an investment account without cash
  /// movement or earned income.
  LedgerApplyResult recordInvestmentValuation({
    required String opId,
    required String accountId,
    required BigInt newTotalValueMinor,
    required String effectiveDate,
    String note = '',
  }) {
    _validateIsoDate(effectiveDate);
    _requireInt64Range(newTotalValueMinor, 'Valuation');
    if (newTotalValueMinor < BigInt.zero) {
      throw const DomainValidationException(
        'negative_valuation',
        'Investment value cannot be negative.',
      );
    }
    final acc = _requireActiveAccount(accountId, effectiveDate);
    if (acc.kind != AccountKind.invest) {
      throw const DomainValidationException(
        'not_investment_account',
        'Valuations apply only to investment accounts.',
      );
    }
    if (_hasLaterAccountActivity(accountId, effectiveDate)) {
      throw const DomainValidationException(
        'valuation_before_later_activity',
        'Use a valuation date on or after the latest movement in this investment.',
      );
    }
    final delta = newTotalValueMinor - acc.balanceMinor;
    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: newTotalValueMinor,
        lastValuationDate: effectiveDate,
        revision: acc.revision + 1,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.investmentValuation,
      effectiveDate: effectiveDate,
      amountMinor: newTotalValueMinor,
      accountId: accountId,
      netWorthDeltaMinor: delta,
      note: note,
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Adjusts an account balance with a required explanation. Not spending/income.
  LedgerApplyResult correctAccountBalance({
    required String opId,
    required String accountId,
    required BigInt targetBalanceMinor,
    required String effectiveDate,
    required String explanation,
  }) {
    _validateIsoDate(effectiveDate);
    _requireInt64Range(targetBalanceMinor, 'Corrected balance');
    if (explanation.trim().isEmpty) {
      throw const DomainValidationException(
        'explanation_required',
        'Explain why this balance correction is needed.',
      );
    }
    final acc = _requireActiveAccount(accountId, effectiveDate);
    if (_hasLaterAccountActivity(accountId, effectiveDate)) {
      throw const DomainValidationException(
        'correction_before_later_activity',
        'Use a correction date on or after the latest movement in this account.',
      );
    }
    _requireAccountBalanceAllowed(acc.kind, targetBalanceMinor);
    final delta = targetBalanceMinor - acc.balanceMinor;
    if (delta == BigInt.zero) {
      throw const DomainValidationException(
        'no_balance_change',
        'Target balance matches current balance.',
      );
    }

    final nextAccounts = Map<String, Account>.from(accounts)
      ..[accountId] = acc.copyWith(
        balanceMinor: targetBalanceMinor,
        revision: acc.revision + 1,
      );
    final entry = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.balanceCorrection,
      effectiveDate: effectiveDate,
      amountMinor: delta,
      accountId: accountId,
      netWorthDeltaMinor: delta,
      note: explanation.trim(),
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        entries: List<LedgerEntry>.from(entries)..add(entry),
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: entry,
    );
  }

  /// Explicitly reverses a prior entry, restoring every linked account,
  /// obligation, excess-split obligation, and bill effect together.
  LedgerApplyResult reverseEntry({
    required String opId,
    required String entryId,
    required String effectiveDate,
    String reason = 'Reversal',
    String? reversalId,
  }) {
    _validateIsoDate(effectiveDate);
    final idx = entries.indexWhere((e) => e.id == entryId);
    if (idx < 0) {
      throw const DomainValidationException(
        'entry_not_found',
        'Entry not found.',
      );
    }
    final target = entries[idx];
    if (target.isReversed || target.kind == LedgerEntryKind.reversal) {
      throw const DomainValidationException(
        'already_reversed',
        'This entry has already been reversed.',
      );
    }

    final nextAccounts = Map<String, Account>.from(accounts);
    final nextObs = Map<String, Obligation>.from(obligations);

    void adjustAcc(String? id, BigInt delta) {
      if (id == null) return;
      final a = nextAccounts[id];
      if (a == null) return;
      final nextBal = a.balanceMinor + delta;
      _requireAccountBalanceAllowed(a.kind, nextBal);
      nextAccounts[id] = a.copyWith(
        balanceMinor: nextBal,
        revision: a.revision + 1,
      );
    }

    // Refuse reversal if an obligation created by this entry already has
    // subsequent unreversed settlements/forgiveness (F19 ambiguity protection).
    // Compensating entries are history; their cancelled originals are already
    // marked isReversed and neither should block correcting the loan.
    bool hasLaterActivityOn(String obId) {
      return entries.any(
        (e) =>
            !e.isReversed &&
            e.kind != LedgerEntryKind.reversal &&
            e.seq > target.seq &&
            (e.obligationId == obId ||
                e.allocations.any((a) => a.obligationId == obId)),
      );
    }

    switch (target.kind) {
      case LedgerEntryKind.income:
      case LedgerEntryKind.refund:
        adjustAcc(target.accountId, -target.amountMinor);
      case LedgerEntryKind.expense:
        adjustAcc(target.accountId, target.amountMinor);
      case LedgerEntryKind.recoverableExpense:
        final obId = target.obligationId!;
        if (hasLaterActivityOn(obId)) {
          throw const DomainValidationException(
            'ambiguous_reversal',
            'Reverse later payments on the linked receivable before reversing this shared expense.',
          );
        }
        adjustAcc(target.accountId, target.amountMinor);
        nextObs.remove(obId);
      case LedgerEntryKind.transfer:
        adjustAcc(target.accountId, target.amountMinor);
        adjustAcc(target.counterAccountId, -target.amountMinor);
      case LedgerEntryKind.lend:
      case LedgerEntryKind.borrow:
        final obId = target.obligationId!;
        if (hasLaterActivityOn(obId)) {
          throw const DomainValidationException(
            'ambiguous_reversal',
            'Reverse later payments on this loan before reversing the loan itself.',
          );
        }
        final accountDelta = target.kind == LedgerEntryKind.lend
            ? target.amountMinor
            : -target.amountMinor;
        adjustAcc(target.accountId, accountDelta);
        nextObs.remove(obId);
      case LedgerEntryKind.settlement:
        final firstOb = nextObs[target.allocations.first.obligationId];
        final dir = firstOb?.direction ?? ObligationDirection.receivable;
        final accountDelta = dir == ObligationDirection.receivable
            ? -target.amountMinor
            : target.amountMinor;
        adjustAcc(target.accountId, accountDelta);
        for (final alloc in target.allocations) {
          final ob = nextObs[alloc.obligationId];
          if (ob == null) continue;
          nextObs[ob.id] = ob.copyWith(
            remainingMinor: ob.remainingMinor + alloc.amountMinor,
            revision: ob.revision + 1,
          );
        }
        if (target.excessObligationId != null) {
          final exId = target.excessObligationId!;
          if (hasLaterActivityOn(exId)) {
            throw const DomainValidationException(
              'ambiguous_reversal',
              'Reverse payments against the excess balance before reversing this settlement.',
            );
          }
          nextObs.remove(exId);
        }
      case LedgerEntryKind.billCreated:
        final billId = target.obligationId!;
        if (hasLaterActivityOn(billId)) {
          throw const DomainValidationException(
            'ambiguous_reversal',
            'Reverse payments on this bill before reversing the bill.',
          );
        }
        nextObs.remove(billId);
      case LedgerEntryKind.billPayment:
        adjustAcc(target.accountId, target.amountMinor);
        final bill = nextObs[target.obligationId!];
        if (bill != null) {
          nextObs[bill.id] = bill.copyWith(
            remainingMinor: bill.remainingMinor + target.amountMinor,
            revision: bill.revision + 1,
          );
        }
      case LedgerEntryKind.forgiveness:
        final ob = nextObs[target.obligationId!];
        if (ob != null) {
          nextObs[ob.id] = ob.copyWith(
            remainingMinor: ob.remainingMinor + target.amountMinor,
            revision: ob.revision + 1,
          );
        }
      case LedgerEntryKind.balanceCorrection:
        adjustAcc(target.accountId, -target.amountMinor);
      case LedgerEntryKind.openingAccount:
      case LedgerEntryKind.openingObligation:
      case LedgerEntryKind.investmentValuation:
      case LedgerEntryKind.reversal:
      case LedgerEntryKind.recategorization:
      case LedgerEntryKind.archiveChange:
        throw const DomainValidationException(
          'cannot_reverse_entry',
          'Use an explicit correction or new valuation for this entry type.',
        );
    }

    final nextEntries = List<LedgerEntry>.from(entries);
    nextEntries[idx] = target.copyWith(isReversed: true);
    final reversal = LedgerEntry(
      id: reversalId ?? 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.reversal,
      effectiveDate: effectiveDate,
      amountMinor: target.amountMinor,
      accountId: target.accountId,
      counterAccountId: target.counterAccountId,
      personId: target.personId,
      categoryId: target.categoryId,
      obligationId: target.obligationId,
      reversedEntryId: target.id,
      netWorthDeltaMinor: target.netWorthDeltaMinor == null
          ? null
          : -target.netWorthDeltaMinor!,
      note: reason,
      seq: _nextSeq,
    );
    nextEntries.add(reversal);

    return LedgerApplyResult(
      state: _copy(
        accounts: nextAccounts,
        obligations: nextObs,
        entries: nextEntries,
        nextSeq: _nextSeq + 1,
      ),
      createdEntry: reversal,
    );
  }

  void _requireAccountBalanceAllowed(AccountKind kind, BigInt nextBalance) {
    _requireInt64Range(nextBalance, 'Account balance');
    if (nextBalance < BigInt.zero && kind != AccountKind.bank) {
      throw DomainValidationException(
        'insufficient_funds',
        '${kind.name} accounts cannot go negative without an explicit correction.',
      );
    }
  }

  LedgerApplyResult _withBudgetAlertsForMutation({
    required LedgerEntry entry,
    required String? categoryId,
    required String monthKey,
  }) {
    if (categoryId == null) {
      return LedgerApplyResult(state: this, createdEntry: entry);
    }
    final limit = effectiveBudgetLimitForMonth(categoryId, monthKey);
    if (limit == null || limit <= BigInt.zero) {
      return LedgerApplyResult(state: this, createdEntry: entry);
    }

    final spent = categorySpentForMonth(categoryId, monthKey);
    final bps = MoneyCodec.ratioBasisPoints(spent, limit);

    final eightyKey =
        '$categoryId|$monthKey|${BudgetAlertLevel.eightyPercent.name}';
    final hundredKey =
        '$categoryId|$monthKey|${BudgetAlertLevel.hundredPercent.name}';

    final alerts = <BudgetAlertEvent>[];
    final nextSent = Set<String>.from(sentBudgetAlertKeys);

    // Crossing both 80% and 100% in one save emits only the higher (100%) warning.
    if (bps >= 10000 && !nextSent.contains(hundredKey)) {
      nextSent.add(hundredKey);
      nextSent.add(eightyKey);
      alerts.add(
        BudgetAlertEvent(
          categoryId: categoryId,
          monthKey: monthKey,
          level: BudgetAlertLevel.hundredPercent,
        ),
      );
    } else if (bps >= 8000 &&
        bps < 10000 &&
        !nextSent.contains(eightyKey) &&
        !nextSent.contains(hundredKey)) {
      nextSent.add(eightyKey);
      alerts.add(
        BudgetAlertEvent(
          categoryId: categoryId,
          monthKey: monthKey,
          level: BudgetAlertLevel.eightyPercent,
        ),
      );
    }

    return LedgerApplyResult(
      state: _copy(sentBudgetAlertKeys: nextSent),
      createdEntry: entry,
      emittedAlerts: alerts,
    );
  }

  bool isEntryArchived(LedgerEntry entry) =>
      entries.reversed
          .where(
            (e) =>
                e.kind == LedgerEntryKind.archiveChange &&
                e.reversedEntryId == entry.id,
          )
          .firstOrNull
          ?.note ==
      'Archived';

  LedgerApplyResult archiveEntry({
    required String opId,
    required String entryId,
    required bool archived,
    required String date,
  }) {
    _validateIsoDate(date);
    final target = entries.where((e) => e.id == entryId).firstOrNull;
    if (target == null || target.kind == LedgerEntryKind.archiveChange) {
      throw const DomainValidationException(
        'entry_not_found',
        'Choose a financial entry.',
      );
    }
    final event = LedgerEntry(
      id: 'entry_$opId',
      opId: opId,
      kind: LedgerEntryKind.archiveChange,
      effectiveDate: date,
      amountMinor: BigInt.zero,
      reversedEntryId: target.id,
      accountId: target.accountId,
      personId: target.personId,
      note: archived ? 'Archived' : 'Restored',
      seq: _nextSeq,
    );
    return LedgerApplyResult(
      state: _copy(entries: [...entries, event], nextSeq: _nextSeq + 1),
      createdEntry: event,
    );
  }

  /// Category corrections are appended; the source entry remains immutable.
  String? effectiveCategoryOf(LedgerEntry entry) {
    return entries.reversed
            .where(
              (e) =>
                  e.kind == LedgerEntryKind.recategorization &&
                  e.reversedEntryId == entry.id &&
                  !e.isReversed,
            )
            .firstOrNull
            ?.categoryId ??
        entry.categoryId;
  }

  /// Computes category spending for [monthKey] (`YYYY-MM`).
  /// Counts personal expense components, paid bill portions, and refunds (negative).
  BigInt categorySpentForMonth(String? categoryId, String monthKey) {
    var total = BigInt.zero;
    for (final e in entries) {
      if (e.isReversed) continue;
      if (effectiveCategoryOf(e) != categoryId) continue;
      if (monthKeyOf(e.effectiveDate) != monthKey) continue;
      if (e.kind == LedgerEntryKind.expense ||
          e.kind == LedgerEntryKind.recoverableExpense ||
          e.kind == LedgerEntryKind.billPayment) {
        total += e.ownCostMinor ?? e.amountMinor;
      } else if (e.kind == LedgerEntryKind.refund) {
        total -= e.amountMinor;
      }
    }
    return total;
  }

  List<MonthlyBudgetProgress> budgetsForMonth(String monthKey) {
    final result = <MonthlyBudgetProgress>[];
    for (final cat in categories.values) {
      final limit = effectiveBudgetLimitForMonth(cat.id, monthKey);
      final spent = categorySpentForMonth(cat.id, monthKey);
      if (limit != null || spent != BigInt.zero) {
        result.add(
          MonthlyBudgetProgress(
            category: cat,
            monthKey: monthKey,
            limitMinor: limit,
            spentMinor: spent,
          ),
        );
      }
    }
    return result;
  }

  HomeTotals computeHomeTotals() {
    var bank = BigInt.zero;
    var cash = BigInt.zero;
    var savings = BigInt.zero;
    var investments = BigInt.zero;
    var positiveHoldings = BigInt.zero;
    var negativeAccounts = BigInt.zero;

    for (final a in accounts.values) {
      switch (a.kind) {
        case AccountKind.bank:
          bank += a.balanceMinor;
        case AccountKind.cash:
          cash += a.balanceMinor;
        case AccountKind.savings:
          savings += a.balanceMinor;
        case AccountKind.invest:
          investments += a.balanceMinor;
      }
      if (a.balanceMinor > BigInt.zero) {
        positiveHoldings += a.balanceMinor;
      } else if (a.balanceMinor < BigInt.zero) {
        negativeAccounts += -a.balanceMinor;
      }
    }

    var owedToYou = BigInt.zero;
    var youOwe = BigInt.zero;
    for (final o in obligations.values) {
      if (o.remainingMinor <= BigInt.zero) continue;
      if (o.direction == ObligationDirection.receivable) {
        owedToYou += o.remainingMinor;
      } else {
        youOwe += o.remainingMinor;
      }
    }

    final bankAndCash = bank + cash;
    final netWorth = bank + cash + savings + investments + owedToYou - youOwe;
    final totalPositiveWithReceivables = positiveHoldings + owedToYou;

    return HomeTotals(
      bankMinor: bank,
      cashMinor: cash,
      savingsMinor: savings,
      investmentsMinor: investments,
      owedToYouMinor: owedToYou,
      youOweMinor: youOwe,
      bankAndCashMinor: bankAndCash,
      netWorthMinor: netWorth,
      positiveHoldingsTotalMinor: totalPositiveWithReceivables,
      negativeAccountsTotalMinor: negativeAccounts,
    );
  }

  PersonBalanceSummary personSummary(String personId) {
    final p = people[personId]!;
    var owed = BigInt.zero;
    var owe = BigInt.zero;
    var openCount = 0;
    for (final o in obligations.values) {
      if (o.personId != personId) continue;
      if (o.remainingMinor <= BigInt.zero) continue;
      openCount++;
      if (o.direction == ObligationDirection.receivable) {
        owed += o.remainingMinor;
      } else {
        owe += o.remainingMinor;
      }
    }
    return PersonBalanceSummary(
      person: p,
      owedToYouMinor: owed,
      youOweMinor: owe,
      openCount: openCount,
    );
  }
}
