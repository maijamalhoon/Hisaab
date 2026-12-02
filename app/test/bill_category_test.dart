import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  for (final concurrent in [false, true]) {
    testWidgets(
      'future bill category ${concurrent ? 'rejects a concurrent payment revision' : 'preserves earlier payments and changes only new ones'}',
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
        await c.addAccount('Bank', AccountKind.bank, BigInt.from(100000), date);
        final account = c.state.accounts.keys.single;
        await c.addBill(
          operationId: 'bill',
          title: 'Rent',
          amount: BigInt.from(10000),
          date: date,
          categoryId: 'cat_food',
        );
        final bill = c.state.obligations.keys.single;
        await c.payBill(
          operationId: 'first',
          billId: bill,
          accountId: account,
          amount: BigInt.from(2000),
          date: date,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: hisaabTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: BillsPage(controller: c),
          ),
        );
        Future<void> tap(String label) async {
          await tester.ensureVisible(find.text(label).last);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          await tester.pumpAndSettle();
        }

        await tap('Change future category');
        expect(
          find.textContaining('Past payment categories stay unchanged'),
          findsOneWidget,
        );
        if (concurrent) {
          await c.payBill(
            operationId: 'incoming',
            billId: bill,
            accountId: account,
            amount: BigInt.from(1000),
            date: date,
          );
        }
        await tap('Shopping');
        if (concurrent) {
          expect(c.state.obligations[bill]!.defaultCategoryId, 'cat_food');
          expect(
            find.textContaining('changed on another device'),
            findsOneWidget,
          );
        } else {
          expect(c.state.obligations[bill]!.defaultCategoryId, 'cat_shopping');
          await c.payBill(
            operationId: 'second',
            billId: bill,
            accountId: account,
            amount: BigInt.from(3000),
            date: date,
          );
          expect(
            c.state.categorySpentForMonth('cat_food', date.substring(0, 7)),
            BigInt.from(2000),
          );
          expect(
            c.state.categorySpentForMonth('cat_shopping', date.substring(0, 7)),
            BigInt.from(3000),
          );
          expect(
            c.state.entries.singleWhere((e) => e.opId == 'first').categoryId,
            'cat_food',
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
