import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'focused allocation edits survive closing, cancellation and a reviewed save',
    (tester) async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      final date = FinanceController.today();
      await c.addAccount('Bank', AccountKind.bank, BigInt.from(100000), date);
      final account = c.state.accounts.keys.single;
      final person = await c.addPerson('Sara', 'Friend');
      for (final item in [('first', 10000), ('second', 20000)]) {
        await c.record(
          kind: MovementKind.lend,
          accountId: account,
          personId: person,
          amount: BigInt.from(item.$2),
          date: date,
          note: item.$1,
          operationId: item.$1,
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => entryForm(
                  context,
                  c,
                  kind: MovementKind.receive,
                  personId: person,
                ),
                child: const Text('Receive'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Receive'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '150');
      await tester.ensureVisible(find.text('Edit'));
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      Finder allocation(String title) => find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextFormField, title),
      );
      await tester.enterText(allocation('first'), '50');
      await tester.enterText(allocation('second'), '100');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(c.state.accounts[account]!.balanceMinor, BigInt.from(70000));
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(allocation('first'), '1');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Review entry'));
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Record'));
      await tester.pumpAndSettle();
      final state = await c.database.loadLedgerState(
        vaultId: FinanceController.vaultId,
      );
      expect(state.accounts[account]!.balanceMinor, BigInt.from(85000));
      expect(state.obligations['ob_first']!.remainingMinor, BigInt.from(5000));
      expect(
        state.obligations['ob_second']!.remainingMinor,
        BigInt.from(10000),
      );
      expect(
        state.entries.last.allocations.map((a) => a.amountMinor).toList(),
        [BigInt.from(5000), BigInt.from(10000)],
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
