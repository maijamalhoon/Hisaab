import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/budgets_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'category budgets use actual spending, preserve month-only edits and restart with fresh spending',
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
      Future<void> tapVisible(Finder finder) async {
        if (find.byType(SnackBar).evaluate().isNotEmpty) {
          await tester.drag(find.byType(SnackBar), const Offset(0, 180));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final date = FinanceController.today();
      final month = date.substring(0, 7);
      await c.addAccount('Bank', AccountKind.bank, BigInt.from(100000), date);
      final bank = c.state.accounts.keys.single;
      await c.record(
        kind: MovementKind.expense,
        accountId: bank,
        amount: BigInt.from(6000),
        date: date,
        categoryId: 'cat_food',
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: BudgetsPage(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Set limit').first);
      await tester.pumpAndSettle();
      await tapVisible(find.text('Set limit').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('budget-limit')), '100');
      await tapVisible(find.widgetWithText(FilledButton, 'Save limit'));
      await tester.pumpAndSettle();
      expect(
        c.state.effectiveBudgetLimitForMonth('cat_food', month),
        BigInt.from(10000),
      );
      expect(
        c.state.categorySpentForMonth('cat_food', month),
        BigInt.from(6000),
      );
      await tester.ensureVisible(find.text('Edit limit').first);
      await tapVisible(find.text('Edit limit').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('budget-limit')), '50');
      await tester.ensureVisible(find.byType(SwitchListTile));
      await tapVisible(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tapVisible(find.widgetWithText(FilledButton, 'Save limit'));
      await tester.pumpAndSettle();
      expect(
        c.state.effectiveBudgetLimitForMonth('cat_food', month),
        BigInt.from(5000),
      );
      expect(find.textContaining('over'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byTooltip('Next month'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tapVisible(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      final next = DateTime(DateTime.now().year, DateTime.now().month + 1);
      final nextMonth =
          '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}';
      expect(
        c.state.effectiveBudgetLimitForMonth('cat_food', nextMonth),
        BigInt.from(10000),
      );
      expect(c.state.categorySpentForMonth('cat_food', nextMonth), BigInt.zero);
      await tester.scrollUntilVisible(
        find.text('New category'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tapVisible(find.text('New category'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('category-name')),
        'Transport',
      );
      await tapVisible(find.widgetWithText(FilledButton, 'Add category'));
      await tester.pumpAndSettle();
      final saved = await c.database.loadLedgerState(
        vaultId: FinanceController.vaultId,
      );
      expect(
        saved.categories.values.where((cat) => cat.name == 'Transport'),
        hasLength(1),
      );
      expect(
        saved.effectiveBudgetLimitForMonth('cat_food', month),
        BigInt.from(5000),
      );
      expect(
        saved.effectiveBudgetLimitForMonth('cat_food', nextMonth),
        BigInt.from(10000),
      );
      expect(saved.accounts[bank]!.balanceMinor, BigInt.from(94000));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
