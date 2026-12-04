import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/forms.dart';

void main() {
  for (final largeText in [false, true]) {
    testWidgets(
      'transfer review shows both accounts and preserves money${largeText ? ' at 200% text' : ''}',
      (tester) async {
        tester.view.physicalSize = Size(largeText ? 320 : 420, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = await FinanceController.attach(
          HisaabDatabase(NativeDatabase.memory()),
        );
        addTearDown(() async {
          await c.close();
          c.dispose();
        });
        final date = FinanceController.today();
        const fromName = 'Everyday bank account';
        const toName = 'Cash wallet for daily spending';
        await c.addAccount(
          fromName,
          AccountKind.bank,
          BigInt.from(100000),
          date,
        );
        await c.addAccount(toName, AccountKind.cash, BigInt.zero, date);
        final from = c.state.accounts.values
            .singleWhere((a) => a.name == fromName)
            .id;
        final to = c.state.accounts.values
            .singleWhere((a) => a.name == toName)
            .id;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(largeText ? 2 : 1)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => entryForm(
                    context,
                    c,
                    kind: MovementKind.transfer,
                    accountId: from,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('entry-amount')), '125.50');
        final destination = find.byType(DropdownButtonFormField<String>).last;
        await tester.ensureVisible(destination);
        await tester.tap(destination);
        await tester.pumpAndSettle();
        await tester.tap(find.text(toName).last);
        await tester.pumpAndSettle();
        for (var review = 0; review < 2; review++) {
          await tester.ensureVisible(find.text('Review entry'));
          await tester.tap(find.text('Review entry'));
          await tester.pumpAndSettle();
          final dialog = find.byType(AlertDialog);
          final dateValue = DateTime.parse(date);
          final dateLabel = MaterialLocalizations.of(tester.element(dialog))
              .formatMediumDate(dateValue);
          for (final text in [
            'From',
            fromName,
            'To',
            toName,
            'Date · $dateLabel, ${dateValue.year}',
          ]) {
            expect(
              find.descendant(of: dialog, matching: find.text(text)),
              findsOneWidget,
            );
          }
          expect(c.state.accounts[from]!.balanceMinor, BigInt.from(100000));
          expect(c.state.accounts[to]!.balanceMinor, BigInt.zero);
          expect(tester.takeException(), isNull);
          if (review == 0) {
            await tester.tap(find.widgetWithText(TextButton, 'Edit'));
            await tester.pumpAndSettle();
          }
        }
        await tester.tap(find.widgetWithText(FilledButton, 'Record'));
        await tester.pumpAndSettle();
        final saved = await c.database.loadLedgerState(
          vaultId: FinanceController.vaultId,
        );
        expect(saved.accounts[from]!.balanceMinor, BigInt.from(87450));
        expect(saved.accounts[to]!.balanceMinor, BigInt.from(12550));
        expect(saved.computeHomeTotals().netWorthMinor, BigInt.from(100000));
        expect(
          saved.entries.where((e) => e.kind == LedgerEntryKind.transfer),
          hasLength(1),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
