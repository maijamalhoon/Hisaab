import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_mobile_feasibility/feasibility_runner.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android native feasibility suite passes', (tester) async {
    final dir = await FeasibilityRunner.getDefaultTempDir();
    final report = await FeasibilityRunner.run(
      tempDir: dir,
      runNativePlatformChecks: true,
    );
    for (final c in report.checks) {
      // ignore: avoid_print
      print('[ANDROID ${c.passed ? 'PASS' : 'FAIL'}] ${c.name}: ${c.detail}');
    }
    expect(report.allPassed, isTrue);
  });
}
