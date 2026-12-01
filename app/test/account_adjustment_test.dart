import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final investment in [false, true]) {
    testWidgets(
      '${investment ? 'valuation' : 'balance correction'} is reviewed, exact and retained in history',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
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
        await c.addAccount(
          'Main account',
          investment ? AccountKind.invest : AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        final accountId = c.state.accounts.keys.single;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: AccountPage(controller: c, accountId: accountId),
          ),
        );
        final action = find.text(
          investment ? 'Update value' : 'Correct balance',
        );
        await tester.ensureVisible(action);
        await tester.tap(action);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('adjustment-value')),
          '1200.25',
        );
        if (!investment) {
          await tester.ensureVisible(find.text('Review change'));
          await tester.tap(find.text('Review change'));
          await tester.pumpAndSettle();
          expect(
            find.text('Add an explanation for your history.'),
            findsOneWidget,
          );
        }
        await tester.ensureVisible(find.byKey(const Key('adjustment-note')));
        await tester.enterText(
          find.byKey(const Key('adjustment-note')),
          'Checked the actual total',
        );
        await tester.ensureVisible(find.text('Review change'));
        await tester.tap(find.text('Review change'));
        await tester.pumpAndSettle();
        expect(c.state.accounts[accountId]!.balanceMinor, BigInt.from(100000));
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
        await tester.pumpAndSettle();
        final state = await c.database.loadLedgerState(
          vaultId: FinanceController.vaultId,
        );
        expect(state.accounts[accountId]!.balanceMinor, BigInt.from(120025));
        expect(
          state.entries.last.kind,
          investment
              ? LedgerEntryKind.investmentValuation
              : LedgerEntryKind.balanceCorrection,
        );
        expect(state.entries.last.netWorthDeltaMinor, BigInt.from(20025));
        expect(
          state.categorySpentForMonth(
            'cat_food',
            FinanceController.today().substring(0, 7),
          ),
          BigInt.zero,
        );
        expect(state.entries.last.note, 'Checked the actual total');
        if (investment) {
          expect(
            state.accounts[accountId]!.lastValuationDate,
            FinanceController.today(),
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
