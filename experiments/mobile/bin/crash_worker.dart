import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:hisaab_mobile_feasibility/feasibility_db.dart';

Future<void> main(List<String> args) async {
  final db = FeasibilityDb(
    FeasibilityDb.openEncrypted(
      File(args[1]),
      hexKey64: Platform.environment['HISAAB_TEST_KEY']!,
    ),
  );
  if (args[0] == 'before-commit') {
    await db.transaction(() async {
      await (db.update(db.accounts)..where((t) => t.id.equals('bank'))).write(
        AccountsCompanion(balanceMinor: Value(BigInt.from(1200))),
      );
      await db
          .into(db.outboxOps)
          .insert(
            OutboxOpsCompanion.insert(
              opId: 'interrupted',
              kind: 'movement',
              payloadJson: '{}',
              createdAtMs: BigInt.zero,
            ),
          );
      stdout.writeln('READY');
      await stdout.flush();
      await Completer<void>().future;
    });
  } else {
    await db.recordMovementAtomic(
      accountId: 'bank',
      deltaMinor: BigInt.from(200),
      opId: 'committed',
      payloadJson: '{}',
    );
    stdout.writeln('READY');
    await stdout.flush();
    await Completer<void>().future;
  }
}
