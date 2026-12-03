import 'ledger_engine.dart';
import 'models.dart';

/// Versioned wire representation. Money is always a decimal integer string.
/// Device lock preferences and private encryption keys never enter sync.
class LedgerCodec {
  /// The batch engine enforces the same int64 boundary after every operation,
  /// while avoiding repeated full JSON serialization of an expanding history.
  static void validateChangedMoney(LedgerState next, LedgerState previous) {
    final low = BigInt.parse('-9223372036854775808'),
        high = BigInt.parse('9223372036854775807');
    void check(BigInt? n) {
      if (n != null && (n < low || n > high)) {
        throw const FormatException('Money exceeds the supported range.');
      }
    }

    for (final a in next.accounts.values) {
      if (!identical(a, previous.accounts[a.id])) check(a.balanceMinor);
    }
    for (final o in next.obligations.values) {
      if (!identical(o, previous.obligations[o.id])) {
        check(o.originalMinor);
        check(o.remainingMinor);
      }
    }
    final budgets = {for (final b in previous.budgetRules) b.id: b};
    for (final b in next.budgetRules) {
      if (!identical(b, budgets[b.id])) check(b.limitMinor);
    }
    final entries = {for (final e in previous.entries) e.id: e};
    for (final e in next.entries) {
      if (!identical(e, entries[e.id])) {
        check(e.amountMinor);
        check(e.ownCostMinor);
        check(e.recoverableMinor);
        check(e.netWorthDeltaMinor);
        for (final a in e.allocations) {
          check(a.amountMinor);
        }
      }
    }
  }

  static Map<String, dynamic> encode(LedgerState s) => {
    'version': 1,
    'currency': s.currencyCode,
    'profile': s.profile,
    'accounts': [
      for (final a in s.accounts.values)
        {
          'id': a.id,
          'name': a.name,
          'kind': a.kind.name,
          'balance': '${a.balanceMinor}',
          'openingDate': a.openingDate,
          'valuationDate': a.lastValuationDate,
          'archived': a.archived,
          'revision': a.revision,
        },
    ],
    'people': [
      for (final p in s.people.values)
        {
          'id': p.id,
          'name': p.name,
          'relationship': p.relationship,
          'color': p.avatarColorHex,
          'seed': p.avatarSeed,
          'photo': p.photoPath,
          'archived': p.archived,
          'revision': p.revision,
        },
    ],
    'categories': [
      for (final c in s.categories.values)
        {
          'id': c.id,
          'name': c.name,
          'icon': c.iconKey,
          'color': c.colorHex,
          'default': c.isDefault,
          'archived': c.archived,
          'revision': c.revision,
        },
    ],
    'obligations': [
      for (final o in s.obligations.values)
        {
          'id': o.id,
          'person': o.personId,
          'title': o.title,
          'direction': o.direction.name,
          'origin': o.origin.name,
          'original': '${o.originalMinor}',
          'remaining': '${o.remainingMinor}',
          'date': o.createdDate,
          'due': o.dueDate,
          'category': o.defaultCategoryId,
          'archived': o.archived,
          'revision': o.revision,
          'seq': o.createdSeq,
        },
    ],
    'budgets': [
      for (final b in s.budgetRules)
        {
          'id': b.id,
          'category': b.categoryId,
          'month': b.effectiveMonth,
          'limit': '${b.limitMinor}',
          'single': b.isSingleMonthOverride,
          'revision': b.revision,
        },
    ],
    'alerts': s.sentBudgetAlertKeys.toList(),
    'entries': [
      for (final e in s.entries)
        {
          'id': e.id,
          'op': e.opId,
          'kind': e.kind.name,
          'date': e.effectiveDate,
          'amount': '${e.amountMinor}',
          'account': e.accountId,
          'counter': e.counterAccountId,
          'person': e.personId,
          'category': e.categoryId,
          'obligation': e.obligationId,
          'excess': e.excessObligationId,
          'allocations': [
            for (final a in e.allocations)
              {'obligation': a.obligationId, 'amount': '${a.amountMinor}'},
          ],
          'own': e.ownCostMinor?.toString(),
          'recoverable': e.recoverableMinor?.toString(),
          'netWorth': e.netWorthDeltaMinor?.toString(),
          'note': e.note,
          'reversedEntry': e.reversedEntryId,
          'reversed': e.isReversed,
          'seq': e.seq,
        },
    ],
  };
  static BigInt money(dynamic value) {
    if (value is! String || !RegExp(r'^-?[0-9]+$').hasMatch(value)) {
      throw const FormatException('Money must be an integer string.');
    }
    final n = BigInt.parse(value);
    if (n < BigInt.parse('-9223372036854775808') ||
        n > BigInt.parse('9223372036854775807')) {
      throw const FormatException('Money exceeds the supported range.');
    }
    return n;
  }

  static LedgerState decode(Map<String, dynamic> d) {
    if (d['version'] != 1) {
      throw const FormatException('Unsupported ledger version.');
    }
    List<Map<String, dynamic>> rows(String key) =>
        (d[key] as List).cast<Map<String, dynamic>>();
    final entries = [
      for (final e in rows('entries'))
        LedgerEntry(
          id: e['id'] as String,
          opId: e['op'] as String,
          kind: LedgerEntryKind.values.byName(e['kind'] as String),
          effectiveDate: e['date'] as String,
          amountMinor: money(e['amount']),
          accountId: e['account'] as String?,
          counterAccountId: e['counter'] as String?,
          personId: e['person'] as String?,
          categoryId: e['category'] as String?,
          obligationId: e['obligation'] as String?,
          excessObligationId: e['excess'] as String?,
          allocations: [
            for (final a
                in (e['allocations'] as List).cast<Map<String, dynamic>>())
              PaymentAllocation(
                obligationId: a['obligation'] as String,
                amountMinor: money(a['amount']),
              ),
          ],
          ownCostMinor: e['own'] == null ? null : money(e['own']),
          recoverableMinor: e['recoverable'] == null
              ? null
              : money(e['recoverable']),
          netWorthDeltaMinor: e['netWorth'] == null
              ? null
              : money(e['netWorth']),
          note: e['note'] as String,
          reversedEntryId: e['reversedEntry'] as String?,
          isReversed: e['reversed'] as bool,
          syncStatus: SyncItemStatus.accepted,
          seq: e['seq'] as int,
        ),
    ];
    return LedgerState(
      currencyCode: d['currency'] as String,
      profile: (d['profile'] as Map<String, dynamic>?) ?? {},
      accounts: {
        for (final a in rows('accounts'))
          a['id'] as String: Account(
            id: a['id'] as String,
            name: a['name'] as String,
            kind: AccountKind.values.byName(a['kind'] as String),
            balanceMinor: money(a['balance']),
            openingDate: a['openingDate'] as String,
            lastValuationDate: a['valuationDate'] as String?,
            archived: a['archived'] as bool,
            revision: a['revision'] as int,
          ),
      },
      people: {
        for (final p in rows('people'))
          p['id'] as String: Person(
            id: p['id'] as String,
            name: p['name'] as String,
            relationship: p['relationship'] as String,
            avatarColorHex: p['color'] as String,
            avatarSeed: p['seed'] as int,
            photoPath: p['photo'] as String?,
            archived: p['archived'] as bool,
            revision: p['revision'] as int,
          ),
      },
      categories: {
        for (final c in rows('categories'))
          c['id'] as String: SpendingCategory(
            id: c['id'] as String,
            name: c['name'] as String,
            iconKey: c['icon'] as String,
            colorHex: c['color'] as String,
            isDefault: c['default'] as bool,
            archived: c['archived'] as bool,
            revision: c['revision'] as int,
          ),
      },
      obligations: {
        for (final o in rows('obligations'))
          o['id'] as String: Obligation(
            id: o['id'] as String,
            personId: o['person'] as String?,
            title: o['title'] as String,
            direction: ObligationDirection.values.byName(
              o['direction'] as String,
            ),
            origin: ObligationOrigin.values.byName(o['origin'] as String),
            originalMinor: money(o['original']),
            remainingMinor: money(o['remaining']),
            createdDate: o['date'] as String,
            dueDate: o['due'] as String?,
            defaultCategoryId: o['category'] as String?,
            archived: o['archived'] as bool,
            revision: o['revision'] as int,
            createdSeq: o['seq'] as int,
          ),
      },
      budgetRules: [
        for (final b in rows('budgets'))
          BudgetRule(
            id: b['id'] as String,
            categoryId: b['category'] as String,
            effectiveMonth: b['month'] as String,
            limitMinor: money(b['limit']),
            isSingleMonthOverride: b['single'] as bool,
            revision: b['revision'] as int,
          ),
      ],
      entries: entries,
      sentBudgetAlertKeys: (d['alerts'] as List).cast<String>().toSet(),
      nextSeq: entries.fold<int>(0, (n, e) => n > e.seq ? n : e.seq) + 1,
    );
  }
}
