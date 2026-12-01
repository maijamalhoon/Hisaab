import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/monthly_spending_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'spending visual excludes principal, unpaid bills and transfers; privacy masks geometry',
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
      final date = FinanceController.today();
      await c.addAccount('Bank', AccountKind.bank, BigInt.from(1000000), date);
      await c.addAccount('Cash', AccountKind.cash, BigInt.zero, date);
      final bank = c.state.accounts.keys.first,
          cash = c.state.accounts.keys.last;
      final person = await c.addPerson('Sara', 'Friend');
      await c.record(
        kind: MovementKind.lend,
        accountId: bank,
        personId: person,
        amount: BigInt.from(20000),
        date: date,
      );
      await c.record(
        kind: MovementKind.receive,
        accountId: bank,
        personId: person,
        amount: BigInt.from(5000),
        date: date,
      );
      await c.record(
        kind: MovementKind.transfer,
        accountId: bank,
        toAccountId: cash,
        amount: BigInt.from(10000),
        date: date,
      );
      await c.addBill(
        operationId: 'bill',
        title: 'Unpaid',
        amount: BigInt.from(90000),
        date: date,
        categoryId: 'cat_food',
      );
      await c.record(
        kind: MovementKind.expense,
        accountId: bank,
        amount: BigInt.from(6000),
        date: date,
        categoryId: 'cat_food',
      );
      await c.record(
        kind: MovementKind.expense,
        accountId: bank,
        amount: BigInt.from(2000),
        date: date,
      );
      Future<void> show() => tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: c,
              builder: (context, _) => SingleChildScrollView(
                child: MonthlySpendingCard(
                  controller: c,
                  month: date.substring(0, 7),
                ),
              ),
            ),
          ),
        ),
      );
      await show();
      await tester.pumpAndSettle();
      expect(find.text('Rs 80'), findsOneWidget);
      expect(find.text('Rs 60'), findsOneWidget);
      expect(find.text('Rs 20'), findsOneWidget);
      expect(find.byType(HoldingsRing), findsOneWidget);
      await tester.ensureVisible(find.text('Food'));
      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      expect(find.text('Rs 60'), findsNWidgets(2));
      await c.togglePrivacy();
      await tester.pumpAndSettle();
      expect(find.byType(HoldingsRing), findsNothing);
      expect(find.text('Rs 60'), findsNothing);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
