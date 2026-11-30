import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android encrypted native account-loan-repayment survives reopening',
    (tester) async {
      final parent = await getTemporaryDirectory();
      final folder = await Directory(
        '${parent.path}/hisaab-integration-${FinanceController.newId()}',
      ).create();
      final file = File('${folder.path}/synthetic.sqlite');
      final key = '${FinanceController.newId()}${FinanceController.newId()}';
      final keyName = 'hisaab.integration.${FinanceController.newId()}';
      const storage = FlutterSecureStorage(
        aOptions: AndroidOptions(resetOnError: false),
      );
      FinanceController? opened;
      try {
        await storage.write(key: keyName, value: key);
        expect(await storage.read(key: keyName), key);
        opened = await FinanceController.attach(
          HisaabDatabase(HisaabDatabase.openEncrypted(file, hexKey64: key)),
        );
        final date = FinanceController.today();
        await opened.addAccount(
          'Synthetic bank',
          AccountKind.bank,
          BigInt.from(1000000),
          date,
        );
        await opened.addPerson('Synthetic person', 'Test only');
        final account = opened.state.accounts.keys.single;
        final person = opened.state.people.keys.single;
        await opened.record(
          kind: MovementKind.lend,
          accountId: account,
          personId: person,
          amount: BigInt.from(200000),
          date: date,
        );
        await opened.record(
          kind: MovementKind.receive,
          accountId: account,
          personId: person,
          amount: BigInt.from(50000),
          date: date,
        );
        await opened.close();
        opened.dispose();
        opened = null;
        final storedKey = await storage.read(key: keyName);
        opened = await FinanceController.attach(
          HisaabDatabase(
            HisaabDatabase.openEncrypted(file, hexKey64: storedKey!),
          ),
        );
        expect(
          opened.state.accounts[account]!.balanceMinor,
          BigInt.from(850000),
        );
        expect(
          opened.state.obligations.values.single.remainingMinor,
          BigInt.from(150000),
        );
        expect(
          opened.state.computeHomeTotals().netWorthMinor,
          BigInt.from(1000000),
        );
        expect(
          await opened.database.select(opened.database.outboxTable).get(),
          hasLength(4),
        );
        final wrong = sqlite3.open(file.path);
        try {
          wrong.execute("PRAGMA hexkey = '${List.filled(32, 'ab').join()}'");
          expect(
            () => wrong.select('SELECT * FROM accounts_table'),
            throwsA(
              isA<SqliteException>().having(
                (e) => e.resultCode,
                'SQLite code',
                26,
              ),
            ),
          );
        } finally {
          wrong.close();
        }
        // ignore: avoid_print
        print(
          'HISAAB_NATIVE_PASS: secure-storage round-trip, encrypted reopen, '
          '10000→lend2000→receive500→cash8500/debt1500/net10000, outbox4, wrong-key26',
        );
      } finally {
        await opened?.close();
        opened?.dispose();
        await storage.delete(key: keyName);
        await folder.delete(recursive: true);
      }
    },
  );
}
