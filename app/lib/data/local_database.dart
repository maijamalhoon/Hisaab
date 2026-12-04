import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../domain/ledger_engine.dart';
import '../domain/models.dart';

part 'local_database.g.dart';

class DeletedVaultException extends StateError {
  DeletedVaultException()
    : super('This account was deleted. Sign out to continue.');
}

class VaultMetaTable extends Table {
  TextColumn get vaultId => text()();
  TextColumn get ownerId => text()();
  TextColumn get currencyCode => text().withDefault(const Constant('PKR'))();
  IntColumn get minorDigits => integer().withDefault(const Constant(2))();
  Int64Column get lastCursor => int64().withDefault(Constant(BigInt.zero))();
  IntColumn get restoreEpoch => integer().withDefault(const Constant(1))();
  TextColumn get vaultStatus => text().withDefault(const Constant('active'))();
  BoolColumn get hideAmounts => boolean().withDefault(const Constant(false))();
  TextColumn get themePreference =>
      text().withDefault(const Constant('system'))();
  BoolColumn get soundsEnabled => boolean().withDefault(const Constant(true))();
  BoolColumn get hapticsEnabled =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get notificationDetailPreview =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {vaultId};
}

class AccountsTable extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get kind => text()();
  Int64Column get balanceMinor => int64()();
  TextColumn get openingDate => text()();
  TextColumn get lastValuationDate => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PeopleTable extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get relationship => text().withDefault(const Constant(''))();
  TextColumn get avatarColorHex => text()();
  IntColumn get avatarSeed => integer()();
  TextColumn get photoPath => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ObligationsTable extends Table {
  TextColumn get id => text()();
  TextColumn get personId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get direction => text()();
  TextColumn get origin => text()();
  Int64Column get originalMinor => int64()();
  Int64Column get remainingMinor => int64()();
  TextColumn get createdDate => text()();
  TextColumn get dueDate => text().nullable()();
  TextColumn get defaultCategoryId => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get revision => integer().withDefault(const Constant(1))();
  IntColumn get createdSeq => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CategoriesTable extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get iconKey => text()();
  TextColumn get colorHex => text()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class BudgetRulesTable extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text()();
  TextColumn get effectiveMonth => text()();
  Int64Column get limitMinor => int64()();
  BoolColumn get isSingleMonthOverride => boolean()();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class BudgetAlertsSentTable extends Table {
  TextColumn get dedupKey => text()();
  TextColumn get categoryId => text()();
  TextColumn get monthKey => text()();
  TextColumn get level => text()();

  @override
  Set<Column<Object>> get primaryKey => {dedupKey};
}

class LedgerEntriesTable extends Table {
  TextColumn get id => text()();
  TextColumn get opId => text()();
  TextColumn get kind => text()();
  TextColumn get effectiveDate => text()();
  Int64Column get amountMinor => int64()();
  TextColumn get accountId => text().nullable()();
  TextColumn get counterAccountId => text().nullable()();
  TextColumn get personId => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get obligationId => text().nullable()();
  TextColumn get excessObligationId => text().nullable()();
  TextColumn get allocationsJson => text().withDefault(const Constant('[]'))();
  Int64Column get ownCostMinor => int64().nullable()();
  Int64Column get recoverableMinor => int64().nullable()();
  Int64Column get netWorthDeltaMinor => int64().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get reversedEntryId => text().nullable()();
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus =>
      text().withDefault(const Constant('localCommitted'))();
  IntColumn get seq => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class OutboxTable extends Table {
  TextColumn get opId => text()();
  TextColumn get commandKind => text()();
  TextColumn get payloadJson => text()();
  TextColumn get payloadHash => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  Int64Column get createdAtMs => int64()();
  Int64Column get updatedAtMs => int64()();

  @override
  Set<Column<Object>> get primaryKey => {opId};
}

class ReviewCandidatesTable extends Table {
  TextColumn get opId => text()();
  TextColumn get reason => text()();
  TextColumn get payloadJson => text()();
  TextColumn get serverStateJson => text()();
  Int64Column get createdAtMs => int64()();
  BoolColumn get resolved => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {opId};
}

class RemindersTable extends Table {
  TextColumn get id => text()();
  TextColumn get obligationId => text()();
  TextColumn get remindAtIso => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  BoolColumn get showDetailsOnLockScreen =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    VaultMetaTable,
    AccountsTable,
    PeopleTable,
    ObligationsTable,
    CategoriesTable,
    BudgetRulesTable,
    BudgetAlertsSentTable,
    LedgerEntriesTable,
    OutboxTable,
    ReviewCandidatesTable,
    RemindersTable,
  ],
)
class HisaabDatabase extends _$HisaabDatabase {
  HisaabDatabase(super.e);

  @override
  int get schemaVersion => 2;

  Future<void> _createPreferences() => customStatement(
    'CREATE TABLE IF NOT EXISTS device_preferences (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createPreferences();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) await _createPreferences();
    },
    // Derived maintenance index: no financial schema/key/data rewrite. It also
    // covers existing schema-2 vaults and keeps status reads away from photos.
    beforeOpen: (_) async => customStatement(
      "CREATE INDEX IF NOT EXISTS outbox_unsettled_status ON outbox_table(status) WHERE status IN ('pending','needsReview')",
    ),
  );

  Future<String?> preference(String key) async => (await customSelect(
    'SELECT value FROM device_preferences WHERE key = ?',
    variables: [Variable.withString(key)],
  ).getSingleOrNull())?.read<String>('value');

  Future<void> setPreference(String key, String value) => customStatement(
    'INSERT INTO device_preferences (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',
    [key, value],
  );

  static QueryExecutor openEncrypted(
    File file, {
    required String hexKey64,
    bool inBackground = true,
  }) {
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hexKey64)) {
      throw ArgumentError('Database key must be a 64-character hex string.');
    }
    void setup(sqlite.Database rawDb) {
      final cipherRows = rawDb.select('PRAGMA cipher;');
      if (cipherRows.isEmpty) {
        throw StateError('SQLite3MultipleCiphers cipher pragma unavailable.');
      }
      rawDb.execute("PRAGMA cipher = 'chacha20';");
      rawDb.execute("PRAGMA hexkey = '$hexKey64';");
      rawDb.select('SELECT count(*) FROM sqlite_master;');
      rawDb.execute('PRAGMA journal_mode = WAL;');
      rawDb.execute('PRAGMA synchronous = FULL;');
      rawDb.execute('PRAGMA foreign_keys = ON;');
      // Verifies key validity immediately on cold open.
      rawDb.select('SELECT count(*) FROM sqlite_master;');
    }

    return inBackground
        ? NativeDatabase.createInBackground(file, setup: setup)
        : NativeDatabase(file, setup: setup);
  }

  /// Ensures default categories and vault metadata exist on a new vault.
  Future<void> initializeVaultIfNeeded({
    required String vaultId,
    required String ownerId,
    required String currencyCode,
  }) async {
    await transaction(() async {
      final vaults = await select(vaultMetaTable).get();
      if (vaults.any((v) => v.vaultId != vaultId || v.ownerId != ownerId)) {
        throw StateError('This local database belongs to a different vault.');
      }
      final existingMeta = await (select(
        vaultMetaTable,
      )..where((t) => t.vaultId.equals(vaultId))).getSingleOrNull();
      if (existingMeta?.vaultStatus == 'deleted') {
        throw DeletedVaultException();
      }
      if (existingMeta == null) {
        await into(vaultMetaTable).insert(
          VaultMetaTableCompanion.insert(
            vaultId: vaultId,
            ownerId: ownerId,
            currencyCode: Value(currencyCode),
          ),
        );
      }

      final defaults = LedgerState.withDefaults(currencyCode: currencyCode);
      for (final cat in defaults.categories.values) {
        await into(categoriesTable).insert(
          CategoriesTableCompanion.insert(
            id: cat.id,
            name: cat.name,
            iconKey: cat.iconKey,
            colorHex: cat.colorHex,
            isDefault: Value(cat.isDefault),
            archived: Value(cat.archived),
            revision: Value(cat.revision),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  Future<LedgerState> loadLedgerState({required String vaultId}) async {
    final meta = await (select(
      vaultMetaTable,
    )..where((t) => t.vaultId.equals(vaultId))).getSingleOrNull();
    final accRows = await select(accountsTable).get();
    final pplRows = await select(peopleTable).get();
    final obRows = await select(obligationsTable).get();
    final catRows = await select(categoriesTable).get();
    final ruleRows = await select(budgetRulesTable).get();
    final alertRows = await select(budgetAlertsSentTable).get();
    final entryRows = await (select(
      ledgerEntriesTable,
    )..orderBy([(t) => OrderingTerm.asc(t.seq)])).get();

    final accounts = <String, Account>{
      for (final r in accRows)
        r.id: Account(
          id: r.id,
          name: r.name,
          kind: AccountKind.values.byName(r.kind),
          balanceMinor: r.balanceMinor,
          openingDate: r.openingDate,
          lastValuationDate: r.lastValuationDate,
          archived: r.archived,
          revision: r.revision,
        ),
    };
    final people = <String, Person>{
      for (final r in pplRows)
        r.id: Person(
          id: r.id,
          name: r.name,
          relationship: r.relationship,
          avatarColorHex: r.avatarColorHex,
          avatarSeed: r.avatarSeed,
          photoPath: r.photoPath,
          archived: r.archived,
          revision: r.revision,
        ),
    };
    final obs = <String, Obligation>{
      for (final r in obRows)
        r.id: Obligation(
          id: r.id,
          personId: r.personId,
          title: r.title,
          direction: ObligationDirection.values.byName(r.direction),
          origin: ObligationOrigin.values.byName(r.origin),
          originalMinor: r.originalMinor,
          remainingMinor: r.remainingMinor,
          createdDate: r.createdDate,
          dueDate: r.dueDate,
          defaultCategoryId: r.defaultCategoryId,
          archived: r.archived,
          revision: r.revision,
          createdSeq: r.createdSeq,
        ),
    };
    final cats = <String, SpendingCategory>{
      for (final r in catRows)
        r.id: SpendingCategory(
          id: r.id,
          name: r.name,
          iconKey: r.iconKey,
          colorHex: r.colorHex,
          isDefault: r.isDefault,
          archived: r.archived,
          revision: r.revision,
        ),
    };
    final rules = [
      for (final r in ruleRows)
        BudgetRule(
          id: r.id,
          categoryId: r.categoryId,
          effectiveMonth: r.effectiveMonth,
          limitMinor: r.limitMinor,
          isSingleMonthOverride: r.isSingleMonthOverride,
          revision: r.revision,
        ),
    ];
    final entries = [
      for (final r in entryRows)
        LedgerEntry(
          id: r.id,
          opId: r.opId,
          kind: LedgerEntryKind.values.byName(r.kind),
          effectiveDate: r.effectiveDate,
          amountMinor: r.amountMinor,
          accountId: r.accountId,
          counterAccountId: r.counterAccountId,
          personId: r.personId,
          categoryId: r.categoryId,
          obligationId: r.obligationId,
          excessObligationId: r.excessObligationId,
          allocations: _decodeAllocations(r.allocationsJson),
          ownCostMinor: r.ownCostMinor,
          recoverableMinor: r.recoverableMinor,
          netWorthDeltaMinor: r.netWorthDeltaMinor,
          note: r.note,
          reversedEntryId: r.reversedEntryId,
          isReversed: r.isReversed,
          syncStatus: SyncItemStatus.values.byName(r.syncStatus),
          seq: r.seq,
        ),
    ];
    final nextSeq = entries.isEmpty
        ? 1
        : entries.map((e) => e.seq).reduce((a, b) => a > b ? a : b) + 1;

    return LedgerState(
      currencyCode: meta?.currencyCode ?? 'PKR',
      profile: jsonDecode(
        await preference('syncedProfile') ?? '{}',
      ) as Map<String, dynamic>,
      accounts: accounts,
      people: people,
      obligations: obs,
      categories: cats,
      budgetRules: rules,
      entries: entries,
      sentBudgetAlertKeys: alertRows.map((a) => a.dedupKey).toSet(),
      nextSeq: nextSeq,
    );
  }

  /// Atomically commits a domain transition, updated projections, and an
  /// outbox command into the encrypted SQLite database in one transaction.
  Future<LedgerApplyResult> commitMutation({
    required String vaultId,
    required String opId,
    required String commandKind,
    required Map<String, Object?> payload,
    required LedgerApplyResult Function(LedgerState current) apply,
    bool injectFault = false,
  }) {
    return transaction(() async {
      if (await preference('deviceMigrationClaim') != null) {
        throw StateError(
          'This device copy is kept read-only after account migration. Open the signed-in account.',
        );
      }
      final hash = commandPayloadHash(commandKind, payload);
      final prior = await (select(
        outboxTable,
      )..where((t) => t.opId.equals(opId))).getSingleOrNull();
      if (prior != null) {
        if (prior.payloadHash != hash) {
          throw StateError(
            'Operation identity was reused with different data.',
          );
        }
        return LedgerApplyResult(
          state: await loadLedgerState(vaultId: vaultId),
        );
      }
      final meta = await (select(
        vaultMetaTable,
      )..where((t) => t.vaultId.equals(vaultId))).getSingle();
      if (meta.vaultStatus != 'active') {
        throw StateError('Vault is not active.');
      }
      final current = await loadLedgerState(vaultId: vaultId);
      final result = apply(current);
      await _persistState(
        result.state,
        previous: current,
        alerts: result.emittedAlerts,
      );

      final nowMs = BigInt.from(DateTime.now().millisecondsSinceEpoch);
      await into(outboxTable).insert(
        OutboxTableCompanion.insert(
          opId: opId,
          commandKind: commandKind,
          payloadJson: jsonEncode(_canonicalValue(payload)),
          payloadHash: hash,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      );
      if (injectFault) {
        throw StateError('injected_local_commit_fault');
      }
      return result;
    });
  }

  static String commandPayloadHash(String kind, Map<String, Object?> payload) =>
      sha256
          .convert(
            utf8.encode(
              jsonEncode(_canonicalValue({'kind': kind, 'payload': payload})),
            ),
          )
          .toString();

  static Object? _canonicalValue(Object? value) {
    if (value is Map<String, Object?>) {
      return {
        for (final key in value.keys.toList()..sort())
          key: _canonicalValue(value[key]),
      };
    }
    if (value is List) return value.map(_canonicalValue).toList();
    return value;
  }

  /// Atomically saves a pure metadata state change (e.g., person/category/budget
  /// limit/currency) with an outbox record.
  Future<LedgerState> commitStateMutation({
    required String vaultId,
    required String opId,
    required String commandKind,
    required Map<String, Object?> payload,
    required LedgerState Function(LedgerState current) apply,
  }) async {
    final res = await commitMutation(
      vaultId: vaultId,
      opId: opId,
      commandKind: commandKind,
      payload: payload,
      apply: (s) => LedgerApplyResult(state: apply(s)),
    );
    return res.state;
  }

  Future<void> replaceProjection(
    LedgerState state, {
    required BigInt cursor,
    required int epoch,
  }) async {
    await transaction(() async {
      final old = await loadLedgerState(
        vaultId: (await select(vaultMetaTable).getSingle()).vaultId,
      );
      await delete(ledgerEntriesTable).go();
      await delete(obligationsTable).go();
      await delete(budgetRulesTable).go();
      await delete(budgetAlertsSentTable).go();
      await delete(peopleTable).go();
      await delete(categoriesTable).go();
      await delete(accountsTable).go();
      await _persistState(
        state,
        previous: LedgerState(currencyCode: old.currencyCode),
      );
      for (final key in state.sentBudgetAlertKeys) {
        final parts = key.split('|');
        if (parts.length == 3) {
          await into(budgetAlertsSentTable).insertOnConflictUpdate(
            BudgetAlertsSentTableCompanion.insert(
              dedupKey: key,
              categoryId: parts[0],
              monthKey: parts[1],
              level: parts[2],
            ),
          );
        }
      }
      await update(vaultMetaTable).write(
        VaultMetaTableCompanion(
          lastCursor: Value(cursor),
          restoreEpoch: Value(epoch),
        ),
      );
    });
  }

  Future<void> _persistState(
    LedgerState state, {
    required LedgerState previous,
    List<BudgetAlertEvent> alerts = const [],
  }) async {
    if (!identical(state.profile, previous.profile)) {
      await setPreference('syncedProfile', jsonEncode(state.profile));
      await setPreference(
        'profileName',
        state.profile['name'] as String? ?? '',
      );
      await setPreference(
        'profileColor',
        state.profile['color'] as String? ?? '#A798FF',
      );
      await setPreference(
        'profilePhoto',
        state.profile['photo'] as String? ?? '',
      );
    }
    if (state.currencyCode != previous.currencyCode) {
      await update(
        vaultMetaTable,
      ).write(VaultMetaTableCompanion(currencyCode: Value(state.currencyCode)));
    }

    final existingAccIds = previous.accounts.keys.toSet();
    for (final id in existingAccIds.difference(state.accounts.keys.toSet())) {
      await (delete(accountsTable)..where((t) => t.id.equals(id))).go();
    }
    for (final a in state.accounts.values) {
      if (identical(a, previous.accounts[a.id])) continue;
      await into(accountsTable).insertOnConflictUpdate(
        AccountsTableCompanion.insert(
          id: a.id,
          name: a.name,
          kind: a.kind.name,
          balanceMinor: a.balanceMinor,
          openingDate: a.openingDate,
          lastValuationDate: Value(a.lastValuationDate),
          archived: Value(a.archived),
          revision: Value(a.revision),
        ),
      );
    }

    for (final p in state.people.values) {
      if (identical(p, previous.people[p.id])) continue;
      await into(peopleTable).insertOnConflictUpdate(
        PeopleTableCompanion.insert(
          id: p.id,
          name: p.name,
          relationship: Value(p.relationship),
          avatarColorHex: p.avatarColorHex,
          avatarSeed: p.avatarSeed,
          photoPath: Value(p.photoPath),
          archived: Value(p.archived),
          revision: Value(p.revision),
        ),
      );
    }

    final existingObIds = previous.obligations.keys.toSet();
    for (final id in existingObIds.difference(state.obligations.keys.toSet())) {
      await (delete(obligationsTable)..where((t) => t.id.equals(id))).go();
    }
    for (final o in state.obligations.values) {
      if (identical(o, previous.obligations[o.id])) continue;
      await into(obligationsTable).insertOnConflictUpdate(
        ObligationsTableCompanion.insert(
          id: o.id,
          personId: Value(o.personId),
          title: o.title,
          direction: o.direction.name,
          origin: o.origin.name,
          originalMinor: o.originalMinor,
          remainingMinor: o.remainingMinor,
          createdDate: o.createdDate,
          dueDate: Value(o.dueDate),
          defaultCategoryId: Value(o.defaultCategoryId),
          archived: Value(o.archived),
          revision: Value(o.revision),
          createdSeq: Value(o.createdSeq),
        ),
      );
    }

    for (final c in state.categories.values) {
      if (identical(c, previous.categories[c.id])) continue;
      await into(categoriesTable).insertOnConflictUpdate(
        CategoriesTableCompanion.insert(
          id: c.id,
          name: c.name,
          iconKey: c.iconKey,
          colorHex: c.colorHex,
          isDefault: Value(c.isDefault),
          archived: Value(c.archived),
          revision: Value(c.revision),
        ),
      );
    }

    if (!identical(state.budgetRules, previous.budgetRules)) {
      await delete(budgetRulesTable).go();
      for (final r in state.budgetRules) {
        await into(budgetRulesTable).insert(
          BudgetRulesTableCompanion.insert(
            id: r.id,
            categoryId: r.categoryId,
            effectiveMonth: r.effectiveMonth,
            limitMinor: r.limitMinor,
            isSingleMonthOverride: r.isSingleMonthOverride,
            revision: Value(r.revision),
          ),
        );
      }
    }
    for (final alert in alerts) {
      await into(budgetAlertsSentTable).insertOnConflictUpdate(
        BudgetAlertsSentTableCompanion.insert(
          dedupKey: alert.dedupKey,
          categoryId: alert.categoryId,
          monthKey: alert.monthKey,
          level: alert.level.name,
        ),
      );
    }

    final previousEntries = {for (final e in previous.entries) e.id: e};
    for (final e in state.entries) {
      if (identical(e, previousEntries[e.id])) continue;
      await into(ledgerEntriesTable).insertOnConflictUpdate(
        LedgerEntriesTableCompanion.insert(
          id: e.id,
          opId: e.opId,
          kind: e.kind.name,
          effectiveDate: e.effectiveDate,
          amountMinor: e.amountMinor,
          accountId: Value(e.accountId),
          counterAccountId: Value(e.counterAccountId),
          personId: Value(e.personId),
          categoryId: Value(e.categoryId),
          obligationId: Value(e.obligationId),
          excessObligationId: Value(e.excessObligationId),
          allocationsJson: Value(
            jsonEncode([
              for (final a in e.allocations)
                {
                  'obligationId': a.obligationId,
                  'amountMinor': a.amountMinor.toString(),
                },
            ]),
          ),
          ownCostMinor: Value(e.ownCostMinor),
          recoverableMinor: Value(e.recoverableMinor),
          netWorthDeltaMinor: Value(e.netWorthDeltaMinor),
          note: Value(e.note),
          reversedEntryId: Value(e.reversedEntryId),
          isReversed: Value(e.isReversed),
          syncStatus: Value(e.syncStatus.name),
          seq: e.seq,
        ),
      );
    }
  }

  static List<PaymentAllocation> _decodeAllocations(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return [
      for (final item in decoded.cast<Map<String, dynamic>>())
        PaymentAllocation(
          obligationId: item['obligationId'] as String,
          amountMinor: BigInt.parse(item['amountMinor'] as String),
        ),
    ];
  }
}
