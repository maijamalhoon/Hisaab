/// Immutable domain models for Hisaab's financial vault.
///
/// Dates use ISO `YYYY-MM-DD` strings for calendar-day stability across
/// time-zone changes (acceptance criteria: date-only obligations never shift day).
library;

enum AccountKind { bank, cash, savings, invest }

enum ObligationDirection {
  /// Someone owes the user.
  receivable,

  /// The user owes someone (or an unpaid personal bill).
  payable,
}

enum ObligationOrigin {
  newLoan,
  openingBalance,
  recoverableExpense,
  excessSplit,
  unpaidBill,
}

enum LedgerEntryKind {
  openingAccount,
  openingObligation,
  income,
  expense,
  recoverableExpense,
  transfer,
  lend,
  borrow,
  settlement,
  billCreated,
  billPayment,
  refund,
  forgiveness,
  investmentValuation,
  balanceCorrection,
  reversal,
  recategorization,
  archiveChange,
}

enum SyncItemStatus { localCommitted, uploading, accepted, needsReview, failed }

class Account {
  const Account({
    required this.id,
    required this.name,
    required this.kind,
    required this.balanceMinor,
    required this.openingDate,
    this.lastValuationDate,
    this.archived = false,
    this.revision = 1,
  });

  final String id;
  final String name;
  final AccountKind kind;
  final BigInt balanceMinor;
  final String openingDate;
  final String? lastValuationDate;
  final bool archived;
  final int revision;

  Account copyWith({
    String? name,
    AccountKind? kind,
    BigInt? balanceMinor,
    String? openingDate,
    String? lastValuationDate,
    bool? archived,
    int? revision,
  }) {
    return Account(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      balanceMinor: balanceMinor ?? this.balanceMinor,
      openingDate: openingDate ?? this.openingDate,
      lastValuationDate: lastValuationDate ?? this.lastValuationDate,
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
    );
  }
}

class Person {
  const Person({
    required this.id,
    required this.name,
    this.relationship = '',
    required this.avatarColorHex,
    required this.avatarSeed,
    this.photoPath,
    this.archived = false,
    this.revision = 1,
  });

  final String id;
  final String name;
  final String relationship;
  final String avatarColorHex;
  final int avatarSeed;
  final String? photoPath;
  final bool archived;
  final int revision;

  Person copyWith({
    String? name,
    String? relationship,
    String? avatarColorHex,
    int? avatarSeed,
    String? photoPath,
    bool clearPhoto = false,
    bool? archived,
    int? revision,
  }) {
    return Person(
      id: id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
    );
  }
}

class Obligation {
  const Obligation({
    required this.id,
    this.personId,
    required this.title,
    required this.direction,
    required this.origin,
    required this.originalMinor,
    required this.remainingMinor,
    required this.createdDate,
    this.dueDate,
    this.defaultCategoryId,
    this.archived = false,
    this.revision = 1,
    this.createdSeq = 0,
  });

  final String id;
  final String? personId;
  final String title;
  final ObligationDirection direction;
  final ObligationOrigin origin;
  final BigInt originalMinor;
  final BigInt remainingMinor;
  final String createdDate;
  final String? dueDate;
  final String? defaultCategoryId;
  final bool archived;
  final int revision;
  final int createdSeq;

  bool get isClosed => remainingMinor == BigInt.zero;
  bool get isBill => origin == ObligationOrigin.unpaidBill;

  Obligation copyWith({
    String? title,
    BigInt? remainingMinor,
    String? dueDate,
    bool clearDueDate = false,
    String? defaultCategoryId,
    bool clearDefaultCategory = false,
    bool? archived,
    int? revision,
  }) {
    return Obligation(
      id: id,
      personId: personId,
      title: title ?? this.title,
      direction: direction,
      origin: origin,
      originalMinor: originalMinor,
      remainingMinor: remainingMinor ?? this.remainingMinor,
      createdDate: createdDate,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      defaultCategoryId: clearDefaultCategory
          ? null
          : (defaultCategoryId ?? this.defaultCategoryId),
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
      createdSeq: createdSeq,
    );
  }
}

class SpendingCategory {
  const SpendingCategory({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorHex,
    this.isDefault = false,
    this.archived = false,
    this.revision = 1,
  });

  final String id;
  final String name;
  final String iconKey;
  final String colorHex;
  final bool isDefault;
  final bool archived;
  final int revision;

  SpendingCategory copyWith({
    String? name,
    String? iconKey,
    String? colorHex,
    bool? archived,
    int? revision,
  }) {
    return SpendingCategory(
      id: id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      isDefault: isDefault,
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
    );
  }
}

/// Budget limit effective from [effectiveMonth] (`YYYY-MM`).
///
/// A "this month only" edit stores an override for that single `YYYY-MM`;
/// a "this and future months" edit stores a recurring baseline rule starting at
/// [effectiveMonth] while leaving prior months' limits unchanged.
class BudgetRule {
  const BudgetRule({
    required this.id,
    required this.categoryId,
    required this.effectiveMonth,
    required this.limitMinor,
    required this.isSingleMonthOverride,
    this.revision = 1,
  });

  final String id;
  final String categoryId;
  final String effectiveMonth;
  final BigInt limitMinor;
  final bool isSingleMonthOverride;
  final int revision;
}

class PaymentAllocation {
  const PaymentAllocation({
    required this.obligationId,
    required this.amountMinor,
  });

  final String obligationId;
  final BigInt amountMinor;
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.opId,
    required this.kind,
    required this.effectiveDate,
    required this.amountMinor,
    this.accountId,
    this.counterAccountId,
    this.personId,
    this.categoryId,
    this.obligationId,
    this.excessObligationId,
    this.allocations = const [],
    this.ownCostMinor,
    this.recoverableMinor,
    this.netWorthDeltaMinor,
    this.note = '',
    this.reversedEntryId,
    this.isReversed = false,
    this.syncStatus = SyncItemStatus.localCommitted,
    this.seq = 0,
  });

  final String id;
  final String opId;
  final LedgerEntryKind kind;
  final String effectiveDate;
  final BigInt amountMinor;
  final String? accountId;
  final String? counterAccountId;
  final String? personId;
  final String? categoryId;
  final String? obligationId;
  final String? excessObligationId;
  final List<PaymentAllocation> allocations;
  final BigInt? ownCostMinor;
  final BigInt? recoverableMinor;
  final BigInt? netWorthDeltaMinor;
  final String note;
  final String? reversedEntryId;
  final bool isReversed;
  final SyncItemStatus syncStatus;
  final int seq;

  LedgerEntry copyWith({
    String? categoryId,
    bool? isReversed,
    SyncItemStatus? syncStatus,
  }) {
    return LedgerEntry(
      id: id,
      opId: opId,
      kind: kind,
      effectiveDate: effectiveDate,
      amountMinor: amountMinor,
      accountId: accountId,
      counterAccountId: counterAccountId,
      personId: personId,
      categoryId: categoryId ?? this.categoryId,
      obligationId: obligationId,
      excessObligationId: excessObligationId,
      allocations: allocations,
      ownCostMinor: ownCostMinor,
      recoverableMinor: recoverableMinor,
      netWorthDeltaMinor: netWorthDeltaMinor,
      note: note,
      reversedEntryId: reversedEntryId,
      isReversed: isReversed ?? this.isReversed,
      syncStatus: syncStatus ?? this.syncStatus,
      seq: seq,
    );
  }
}

enum BudgetAlertLevel { eightyPercent, hundredPercent }

class BudgetAlertEvent {
  const BudgetAlertEvent({
    required this.categoryId,
    required this.monthKey,
    required this.level,
  });

  final String categoryId;
  final String monthKey;
  final BudgetAlertLevel level;

  String get dedupKey => '$categoryId|$monthKey|${level.name}';
}

class HomeTotals {
  const HomeTotals({
    required this.bankMinor,
    required this.cashMinor,
    required this.savingsMinor,
    required this.investmentsMinor,
    required this.owedToYouMinor,
    required this.youOweMinor,
    required this.bankAndCashMinor,
    required this.netWorthMinor,
    required this.positiveHoldingsTotalMinor,
    required this.negativeAccountsTotalMinor,
  });

  final BigInt bankMinor;
  final BigInt cashMinor;
  final BigInt savingsMinor;
  final BigInt investmentsMinor;
  final BigInt owedToYouMinor;
  final BigInt youOweMinor;
  final BigInt bankAndCashMinor;
  final BigInt netWorthMinor;
  final BigInt positiveHoldingsTotalMinor;
  final BigInt negativeAccountsTotalMinor;
}

class PersonBalanceSummary {
  const PersonBalanceSummary({
    required this.person,
    required this.owedToYouMinor,
    required this.youOweMinor,
    required this.openCount,
  });

  final Person person;
  final BigInt owedToYouMinor;
  final BigInt youOweMinor;
  final int openCount;

  BigInt get netMinor => owedToYouMinor - youOweMinor;
  bool get hasBothDirections =>
      owedToYouMinor > BigInt.zero && youOweMinor > BigInt.zero;
  bool get allSettled =>
      owedToYouMinor == BigInt.zero && youOweMinor == BigInt.zero;
}

class MonthlyBudgetProgress {
  const MonthlyBudgetProgress({
    required this.category,
    required this.monthKey,
    required this.limitMinor,
    required this.spentMinor,
  });

  final SpendingCategory category;
  final String monthKey;
  final BigInt? limitMinor;
  final BigInt spentMinor;

  BigInt? get remainingMinor =>
      limitMinor == null ? null : limitMinor! - spentMinor;

  BigInt get excessMinor => (limitMinor != null && spentMinor > limitMinor!)
      ? spentMinor - limitMinor!
      : BigInt.zero;

  bool get isOverBudget => excessMinor > BigInt.zero;
}
