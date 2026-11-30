import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'feasibility_db.g.dart';

class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  Int64Column get balanceMinor => int64()();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class OutboxOps extends Table {
  TextColumn get opId => text()();
  TextColumn get kind => text()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  Int64Column get createdAtMs => int64()();

  @override
  Set<Column<Object>> get primaryKey => {opId};
}

class MigrationMarker extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Accounts, OutboxOps, MigrationMarker])
class FeasibilityDb extends _$FeasibilityDb {
  FeasibilityDb(
    super.e, {
    this.targetSchemaVersion = 1,
    this.failMigration = false,
  });

  final int targetSchemaVersion;
  final bool failMigration;

  @override
  int get schemaVersion => targetSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(accounts);
      await m.createTable(outboxOps);
      if (targetSchemaVersion >= 2) {
        await m.createTable(migrationMarker);
      }
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(migrationMarker);
        await into(migrationMarker).insert(
          MigrationMarkerCompanion.insert(key: 'migrated_to', value: 'v2'),
          mode: InsertMode.insertOrReplace,
        );
        if (failMigration) throw StateError('injected_migration_fault');
      }
    },
  );

  static QueryExecutor openEncrypted(
    File file, {
    required String hexKey64,
    void Function(String cipherName)? onCipherVerified,
  }) {
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hexKey64)) {
      throw ArgumentError('Expected 64-char hex 256-bit key.');
    }
    return NativeDatabase(
      file,
      setup: (rawDb) {
        final cipherRows = rawDb.select('PRAGMA cipher;');
        if (cipherRows.isEmpty) {
          throw StateError(
            'SQLite3MultipleCiphers PRAGMA cipher returned empty',
          );
        }
        final cipherName = cipherRows.first.values.first.toString();
        onCipherVerified?.call(cipherName);

        // High-entropy synthetic passphrase input. This is not a claim that
        // SQLite3MC's hexkey pragma bypasses the selected cipher's KDF.
        rawDb.execute("PRAGMA cipher = 'chacha20';");
        rawDb.execute("PRAGMA hexkey = '$hexKey64';");
        // Force decryption before changing journal configuration.
        rawDb.select('SELECT count(*) FROM sqlite_master;');
        rawDb.execute('PRAGMA journal_mode = WAL;');
        rawDb.execute('PRAGMA synchronous = FULL;');
        rawDb.execute('PRAGMA foreign_keys = ON;');
      },
    );
  }

  /// Atomically updates an account projection and inserts an outbox operation.
  Future<void> recordMovementAtomic({
    required String accountId,
    required BigInt deltaMinor,
    required String opId,
    required String payloadJson,
    bool injectFault = false,
  }) {
    final canonicalIntent = jsonEncode({
      'accountId': accountId,
      'deltaMinor': deltaMinor.toString(),
      'payload': payloadJson,
    });
    return transaction(() async {
      final prior = await (select(
        outboxOps,
      )..where((t) => t.opId.equals(opId))).getSingleOrNull();
      if (prior != null) {
        if (prior.payloadJson != canonicalIntent) {
          throw StateError('operation_id_payload_mismatch');
        }
        return;
      }
      final account = await (select(
        accounts,
      )..where((t) => t.id.equals(accountId))).getSingle();
      final nextBalance = account.balanceMinor + deltaMinor;
      final max = (BigInt.one << 63) - BigInt.one;
      final min = -(BigInt.one << 63);
      if (nextBalance < min || nextBalance > max) {
        throw RangeError('minor_units_overflow');
      }
      await (update(accounts)..where((t) => t.id.equals(accountId))).write(
        AccountsCompanion(
          balanceMinor: Value(nextBalance),
          revision: Value(account.revision + 1),
        ),
      );
      await into(outboxOps).insert(
        OutboxOpsCompanion.insert(
          opId: opId,
          kind: 'movement',
          payloadJson: canonicalIntent,
          createdAtMs: BigInt.from(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      if (injectFault) {
        throw StateError('injected_atomic_fault');
      }
    });
  }
}
