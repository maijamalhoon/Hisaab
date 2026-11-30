import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_mobile_feasibility/feasibility_runner.dart';

void main() {
  test(
    'Drift + sqlite3mc encrypted DB, BigInt, atomic outbox, migration',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('hisaab_db_test_');
      try {
        final report = await FeasibilityRunner.run(
          tempDir: tempDir,
          runNativePlatformChecks: false,
        );
        for (final c in report.checks) {
          // ignore: avoid_print
          print('[${c.passed ? 'PASS' : 'FAIL'}] ${c.name}: ${c.detail}');
        }
        expect(report.allPassed, isTrue);
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    },
  );
}
