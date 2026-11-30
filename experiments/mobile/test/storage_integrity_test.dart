import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_mobile_feasibility/feasibility_db.dart';
import 'package:sqlite3/sqlite3.dart';

// Synthetic test keys only. Never use this fixture or its keys for real records.
final key = List.filled(32, 'a7').join();
final otherKey = List.filled(32, 'd4').join();
const sentinel = 'HISAAB_SYNTHETIC_PRIVATE_SENTINEL_20261201';

void main() {
  late Directory directory;
  late File file;
  final opened = <FeasibilityDb>[];

  FeasibilityDb open({int version = 1, bool failMigration = false}) {
    final db = FeasibilityDb(
      FeasibilityDb.openEncrypted(file, hexKey64: key),
      targetSchemaVersion: version,
      failMigration: failMigration,
    );
    opened.add(db);
    return db;
  }

  Future<void> seed(FeasibilityDb db, BigInt balance) async {
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            id: 'bank',
            name: sentinel,
            balanceMinor: balance,
          ),
        );
  }

  Future<BigInt> balance(FeasibilityDb db) async =>
      (await db.select(db.accounts).getSingle()).balanceMinor;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    directory = await Directory.systemTemp.createTemp('hisaab_integrity_');
    file = File('${directory.path}/vault.sqlite');
  });
  tearDown(() async {
    for (final db in opened) {
      await db.close();
    }
    opened.clear();
    // Only this test's verified, freshly-created temporary directory is removed.
    if (directory.existsSync()) await directory.delete(recursive: true);
  });

  test(
    'encrypted database and live WAL contain no plaintext fixture',
    () async {
      final db = open();
      await seed(db, BigInt.from(1000));
      await db.customStatement('PRAGMA wal_autocheckpoint = 0');
      await db.recordMovementAtomic(
        accountId: 'bank',
        deltaMinor: BigInt.from(123),
        opId: 'private-operation',
        payloadJson: sentinel,
      );
      for (final candidate in [file, File('${file.path}-wal')]) {
        expect(candidate.existsSync(), isTrue);
        final bytes = candidate.readAsBytesSync();
        expect(bytes, isNotEmpty);
        expect(latin1.decode(bytes).contains(sentinel), isFalse);
        expect(latin1.decode(bytes).contains('SQLite format 3'), isFalse);
      }
      expect(
        (await db.customSelect('PRAGMA synchronous').getSingle())
            .data
            .values
            .single,
        2,
      ); // FULL
      expect(
        (await db.customSelect('PRAGMA foreign_keys').getSingle())
            .data
            .values
            .single,
        1,
      );
    },
  );

  test(
    'no-key and wrong-key reads fail with NOTADB; correct key still works',
    () async {
      final db = open();
      await seed(db, BigInt.from(1234));
      await db.close();
      opened.remove(db);
      for (final attemptedKey in <String?>[null, otherKey]) {
        final raw = sqlite3.open(file.path);
        try {
          if (attemptedKey != null) {
            raw.execute("PRAGMA cipher = 'chacha20'");
            raw.execute("PRAGMA hexkey = '$attemptedKey'");
          }
          expect(
            () => raw.select('SELECT * FROM accounts'),
            throwsA(
              isA<SqliteException>().having((e) => e.resultCode, 'code', 26),
            ),
          );
        } finally {
          raw.close();
        }
      }
      expect(await balance(open()), BigInt.from(1234));
    },
  );

  test(
    'same operation retry is idempotent; changed delta is rejected atomically',
    () async {
      final db = open();
      await seed(db, BigInt.from(1000));
      for (var attempt = 0; attempt < 2; attempt++) {
        await db.recordMovementAtomic(
          accountId: 'bank',
          deltaMinor: BigInt.from(200),
          opId: 'same-op',
          payloadJson: '{}',
        );
      }
      await expectLater(
        db.recordMovementAtomic(
          accountId: 'bank',
          deltaMinor: BigInt.from(201),
          opId: 'same-op',
          payloadJson: '{}',
        ),
        throwsStateError,
      );
      expect(await balance(db), BigInt.from(1200));
      expect(await db.select(db.outboxOps).get(), hasLength(1));
      expect((await db.select(db.accounts).getSingle()).revision, 2);
    },
  );

  test('signed int64 bounds reject overflow without writing outbox', () async {
    for (final edge in [(BigInt.one << 63) - BigInt.one, -(BigInt.one << 63)]) {
      final db = open();
      await seed(db, edge);
      await expectLater(
        db.recordMovementAtomic(
          accountId: 'bank',
          deltaMinor: edge.isNegative ? -BigInt.one : BigInt.one,
          opId: 'overflow',
          payloadJson: '{}',
        ),
        throwsRangeError,
      );
      expect(await balance(db), edge);
      expect(await db.select(db.outboxOps).get(), isEmpty);
      await (db.delete(db.accounts)).go();
      await db.close();
      opened.remove(db);
    }
  });

  test('failed encrypted migration rolls back and retry preserves pending operation', () async {
    final db = open();
    await seed(db, BigInt.from(1000));
    await db.recordMovementAtomic(
      accountId: 'bank',
      deltaMinor: BigInt.from(-100),
      opId: 'pending',
      payloadJson: '{}',
    );
    await db.close();
    opened.remove(db);
    final broken = open(version: 2, failMigration: true);
    await expectLater(broken.select(broken.accounts).get(), throwsStateError);
    await broken.close();
    opened.remove(broken);
    final retry = open(version: 2);
    expect(await balance(retry), BigInt.from(900));
    expect((await retry.select(retry.outboxOps).getSingle()).opId, 'pending');
    expect((await retry.select(retry.migrationMarker).getSingle()).value, 'v2');
    expect(
      (await retry.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      2,
    );
  });

  test(
    'encrypted online backup restores exact balance and pending operation',
    () async {
      final db = open();
      final exact = BigInt.parse('9007199254740993');
      await seed(db, exact);
      await db.recordMovementAtomic(
        accountId: 'bank',
        deltaMinor: BigInt.from(500),
        opId: 'backup-pending',
        payloadJson: sentinel,
      );
      final backupFile = File('${directory.path}/backup.sqlite');
      final source = sqlite3.open(file.path);
      final destination = sqlite3.open(backupFile.path);
      try {
        for (final raw in [source, destination]) {
          raw.execute("PRAGMA cipher = 'chacha20'");
          raw.execute("PRAGMA hexkey = '$key'");
        }
        await source.backup(destination).drain<void>();
      } finally {
        source.close();
        destination.close();
      }
      final restored = FeasibilityDb(
        FeasibilityDb.openEncrypted(backupFile, hexKey64: key),
      );
      opened.add(restored);
      expect(await balance(restored), exact + BigInt.from(500));
      expect(
        (await restored.select(restored.outboxOps).getSingle()).opId,
        'backup-pending',
      );
      expect(
        latin1.decode(backupFile.readAsBytesSync()).contains(sentinel),
        isFalse,
      );
      final unkeyed = sqlite3.open(backupFile.path);
      try {
        expect(
          () => unkeyed.select('SELECT * FROM accounts'),
          throwsA(isA<SqliteException>()),
        );
      } finally {
        unkeyed.close();
      }
    },
  );

  for (final mode in ['before-commit', 'after-commit']) {
    test(
      'process termination $mode recovers consistent balance and outbox',
      () async {
        final db = open();
        await seed(db, BigInt.from(1000));
        await db.close();
        opened.remove(db);
        final dart = Platform.environment['HISAAB_DART'];
        expect(
          dart,
          isNotNull,
          reason: 'Set HISAAB_DART to the SDK dart executable',
        );
        final child = await Process.start(
          dart!,
          ['run', 'bin/crash_worker.dart', mode, file.path],
          workingDirectory: Directory.current.path,
          environment: {'HISAAB_TEST_KEY': key},
        );
        final stderr = child.stderr.transform(utf8.decoder).join();
        try {
          final reached = await child.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .firstWhere((line) => line == 'READY')
              .timeout(const Duration(seconds: 90));
          expect(reached, 'READY');
          expect(child.kill(), isTrue);
          await child.exitCode.timeout(const Duration(seconds: 15));
          final reopened = open();
          expect(
            await balance(reopened),
            BigInt.from(mode == 'after-commit' ? 1200 : 1000),
          );
          expect(
            await reopened.select(reopened.outboxOps).get(),
            hasLength(mode == 'after-commit' ? 1 : 0),
          );
        } catch (e) {
          child.kill();
          await child.exitCode;
          fail('$e; child stderr: ${await stderr}');
        }
      },
    );
  }
}
