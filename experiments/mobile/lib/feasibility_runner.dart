import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'feasibility_db.dart';

class FeasibilityCheck {
  const FeasibilityCheck({
    required this.name,
    required this.passed,
    required this.detail,
  });

  final String name;
  final bool passed;
  final String detail;
}

class FeasibilityReport {
  const FeasibilityReport({required this.checks, required this.deviceInfo});

  final List<FeasibilityCheck> checks;
  final Map<String, Object?> deviceInfo;

  bool get allPassed => checks.every((c) => c.passed);
}

class FeasibilityRunner {
  static const _channel = MethodChannel('com.hisaab.feasibility/device');

  static String _randomHexKey64() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Future<FeasibilityReport> run({
    required Directory tempDir,
    bool runNativePlatformChecks = true,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final checks = <FeasibilityCheck>[];
    var deviceInfo = <String, Object?>{};

    final keyA = _randomHexKey64();
    final keyB = _randomHexKey64();
    final dbFile = File(p.join(tempDir.path, 'hisaab_feasibility.sqlite'));
    if (dbFile.existsSync()) dbFile.deleteSync();
    final walFile = File('${dbFile.path}-wal');
    if (walFile.existsSync()) walFile.deleteSync();
    final shmFile = File('${dbFile.path}-shm');
    if (shmFile.existsSync()) shmFile.deleteSync();

    String? detectedCipher;
    final bigValue = BigInt.parse('9007199254740993'); // > 2^53 - 1

    // 1. Cold open + cipher verification + WAL + 64-bit integer round trip
    try {
      final db = FeasibilityDb(
        FeasibilityDb.openEncrypted(
          dbFile,
          hexKey64: keyA,
          onCipherVerified: (c) => detectedCipher = c,
        ),
      );
      await db
          .into(db.accounts)
          .insert(
            AccountsCompanion.insert(
              id: 'acc_1',
              name: 'Meezan Bank',
              balanceMinor: bigValue,
            ),
          );
      final readBack = await (db.select(
        db.accounts,
      )..where((t) => t.id.equals('acc_1'))).getSingle();
      final walResult = await db
          .customSelect('PRAGMA journal_mode;')
          .getSingle();
      final journalMode = walResult.data.values.first.toString().toLowerCase();
      await db.close();

      final ok =
          detectedCipher != null &&
          detectedCipher!.isNotEmpty &&
          readBack.balanceMinor == bigValue &&
          journalMode == 'wal';
      checks.add(
        FeasibilityCheck(
          name: 'Encrypted sqlite3mc open, WAL & BigInt 9007199254740993',
          passed: ok,
          detail:
              'cipher=$detectedCipher, journal=$journalMode, val=${readBack.balanceMinor}',
        ),
      );
    } catch (e) {
      checks.add(
        FeasibilityCheck(
          name: 'Encrypted sqlite3mc open, WAL & BigInt 9007199254740993',
          passed: false,
          detail: '$e',
        ),
      );
    }

    // 2. Wrong-key denial
    try {
      var failedWithWrongKey = false;
      final wrongDb = FeasibilityDb(
        FeasibilityDb.openEncrypted(dbFile, hexKey64: keyB),
      );
      try {
        await wrongDb.select(wrongDb.accounts).get();
      } on SqliteException catch (e) {
        failedWithWrongKey = e.resultCode == 26;
      } finally {
        await wrongDb.close();
      }
      checks.add(
        FeasibilityCheck(
          name: 'Wrong-key database read rejected',
          passed: failedWithWrongKey,
          detail: failedWithWrongKey
              ? 'Rejected as expected'
              : 'Unexpectedly opened!',
        ),
      );
    } on SqliteException catch (e) {
      checks.add(
        FeasibilityCheck(
          name: 'Wrong-key database read rejected',
          passed: e.resultCode == 26,
          detail: 'Setup rejected with SQLite code ${e.resultCode}',
        ),
      );
    }

    // 3. Reopen with right key + atomic projection/outbox + rollback negative control
    try {
      final db = FeasibilityDb(
        FeasibilityDb.openEncrypted(dbFile, hexKey64: keyA),
      );
      // Fault injection must leave balance and outbox unchanged
      var faultCaught = false;
      try {
        await db.recordMovementAtomic(
          accountId: 'acc_1',
          deltaMinor: BigInt.from(-500),
          opId: 'op_rollback',
          payloadJson: '{"amount":"500"}',
          injectFault: true,
        );
      } catch (_) {
        faultCaught = true;
      }

      // Valid movement must commit both balance and outbox atomically
      await db.recordMovementAtomic(
        accountId: 'acc_1',
        deltaMinor: BigInt.from(2500),
        opId: 'op_commit_1',
        payloadJson: '{"amount":"2500"}',
      );

      final acc = await (db.select(
        db.accounts,
      )..where((t) => t.id.equals('acc_1'))).getSingle();
      final ops = await db.select(db.outboxOps).get();
      await db.close();

      final ok =
          faultCaught &&
          acc.balanceMinor == bigValue + BigInt.from(2500) &&
          ops.length == 1 &&
          ops.single.opId == 'op_commit_1';
      checks.add(
        FeasibilityCheck(
          name: 'Atomic projection + outbox commit & rollback',
          passed: ok,
          detail:
              'balance=${acc.balanceMinor}, outboxCount=${ops.length}, faultCaught=$faultCaught',
        ),
      );
    } catch (e) {
      checks.add(
        FeasibilityCheck(
          name: 'Atomic projection + outbox commit & rollback',
          passed: false,
          detail: '$e',
        ),
      );
    }

    // 4. Schema migration v1 -> v2 on encrypted DB preserves data
    FeasibilityDb? dbV2;
    try {
      dbV2 = FeasibilityDb(
        FeasibilityDb.openEncrypted(dbFile, hexKey64: keyA),
        targetSchemaVersion: 2,
      );
      final acc = await (dbV2.select(
        dbV2.accounts,
      )..where((t) => t.id.equals('acc_1'))).getSingle();
      final ops = await dbV2.select(dbV2.outboxOps).get();
      final marker = await (dbV2.select(
        dbV2.migrationMarker,
      )..where((t) => t.key.equals('migrated_to'))).getSingle();

      final ok =
          acc.balanceMinor == bigValue + BigInt.from(2500) &&
          acc.revision == 2 &&
          ops.length == 1 &&
          marker.value == 'v2';
      checks.add(
        FeasibilityCheck(
          name: 'Encrypted schema migration v1 -> v2 preserves records',
          passed: ok,
          detail:
              'revision=${acc.revision}, marker=${marker.value}, ops=${ops.length}',
        ),
      );
    } catch (e) {
      checks.add(
        FeasibilityCheck(
          name: 'Encrypted schema migration v1 -> v2 preserves records',
          passed: false,
          detail: '$e',
        ),
      );
    } finally {
      await dbV2?.close();
    }

    if (runNativePlatformChecks) {
      // 5. Android Keystore hardware probe + device metadata
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>(
          'probeDeviceAndKeystore',
        );
        deviceInfo = raw ?? <String, Object?>{};
        final ok = deviceInfo['keystoreRoundTripOk'] == true;
        checks.add(
          FeasibilityCheck(
            name: 'Android Keystore AES-GCM key round-trip & device probe',
            passed: ok,
            detail:
                'model=${deviceInfo['manufacturer']} ${deviceInfo['model']}, '
                'sdk=${deviceInfo['sdkInt']}, abis=${deviceInfo['supportedAbis']}, '
                'inSecureHw=${deviceInfo['insideSecureHardware']}, '
                'secLevel=${deviceInfo['securityLevel']}, '
                'strongBox=${deviceInfo['hasStrongBoxFeature']}',
          ),
        );
      } catch (e) {
        checks.add(
          FeasibilityCheck(
            name: 'Android Keystore AES-GCM key round-trip & device probe',
            passed: false,
            detail: '$e',
          ),
        );
      }

      // 6. flutter_secure_storage v11 Keystore storage round-trip
      try {
        const storage = FlutterSecureStorage(
          aOptions: AndroidOptions(
            resetOnError: false,
            storageNamespace: 'hisaab_feasibility',
          ),
        );
        await storage.write(key: 'vault_key_probe', value: keyA);
        final readKey = await storage.read(key: 'vault_key_probe');
        await storage.delete(key: 'vault_key_probe');
        checks.add(
          FeasibilityCheck(
            name: 'flutter_secure_storage v11 Keystore read/write/delete',
            passed: readKey == keyA,
            detail: readKey == keyA ? 'Round-trip matched' : 'Mismatch',
          ),
        );
      } catch (e) {
        checks.add(
          FeasibilityCheck(
            name: 'flutter_secure_storage v11 Keystore read/write/delete',
            passed: false,
            detail: '$e',
          ),
        );
      }

      // 7. local_auth capability check
      try {
        final auth = LocalAuthentication();
        final isSupported = await auth.isDeviceSupported();
        final canCheck = await auth.canCheckBiometrics;
        final types = await auth.getAvailableBiometrics();
        checks.add(
          FeasibilityCheck(
            name: 'local_auth biometric capability probe',
            passed: true,
            detail:
                'isDeviceSupported=$isSupported, canCheck=$canCheck, types=$types',
          ),
        );
      } catch (e) {
        checks.add(
          FeasibilityCheck(
            name: 'local_auth biometric capability probe',
            passed: false,
            detail: '$e',
          ),
        );
      }
    }

    return FeasibilityReport(checks: checks, deviceInfo: deviceInfo);
  }

  static Future<Directory> getDefaultTempDir() => getTemporaryDirectory();
}
