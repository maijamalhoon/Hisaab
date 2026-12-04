import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('bills persist partial payments by month, reject invalid dates, and reverse together', () async {
    final folder = await Directory.systemTemp.createTemp('hisaab_bills_');
    final file = File('${folder.path}/synthetic.sqlite');
    final key = 'c7' * 32;
    HisaabDatabase open() => HisaabDatabase(
      HisaabDatabase.openEncrypted(file, hexKey64: key, inBackground: false),
    );
    var c = await FinanceController.attach(open());
    addTearDown(() async {
      await c.close();
      c.dispose();
      await folder.delete(recursive: true);
    });
    await c.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(1000000),
      '2026-11-01',
    );
    final bank = c.state.accounts.keys.single;
    await c.addBill(
      operationId: 'bill',
      title: 'Food bill',
      amount: BigInt.from(100000),
      date: '2026-11-15',
      dueDate: '2026-12-15',
      categoryId: 'cat_food',
    );
    expect(c.state.accounts[bank]!.balanceMinor, BigInt.from(1000000));
    expect(c.state.computeHomeTotals().netWorthMinor, BigInt.from(900000));
    await expectLater(
      c.payBill(
        operationId: 'invalid',
        billId: 'bill_bill',
        accountId: bank,
        amount: BigInt.from(100),
        date: '2026-11-14',
      ),
      throwsA(isA<DomainValidationException>()),
    );
    for (var attempt = 0; attempt < 2; attempt++) {
      await c.payBill(
        operationId: 'nov',
        billId: 'bill_bill',
        accountId: bank,
        amount: BigInt.from(40000),
        date: '2026-11-20',
      );
    }
    await c.payBill(
      operationId: 'dec',
      billId: 'bill_bill',
      accountId: bank,
      amount: BigInt.from(60000),
      date: '2026-12-01',
    );
    await c.close();
    c.dispose();
    c = await FinanceController.attach(open());
    expect(c.state.obligations['bill_bill']!.isClosed, isTrue);
    expect(c.state.obligations['bill_bill']!.dueDate, '2026-12-15');
    expect(c.state.accounts[bank]!.balanceMinor, BigInt.from(900000));
    expect(
      c.state.categorySpentForMonth('cat_food', '2026-11'),
      BigInt.from(40000),
    );
    expect(
      c.state.categorySpentForMonth('cat_food', '2026-12'),
      BigInt.from(60000),
    );
    expect(c.state.computeHomeTotals().netWorthMinor, BigInt.from(900000));
    await c.reverse('entry_dec', 'Wrong payment');
    expect(
      c.state.obligations['bill_bill']!.remainingMinor,
      BigInt.from(60000),
    );
    expect(c.state.accounts[bank]!.balanceMinor, BigInt.from(960000));
    expect(c.state.categorySpentForMonth('cat_food', '2026-12'), BigInt.zero);
    expect(c.state.computeHomeTotals().netWorthMinor, BigInt.from(900000));
  });

  test('opening opposite debts and new loan due dates retain intent without invented cash', () async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    final date = FinanceController.today();
    await c.addAccount('Bank', AccountKind.bank, BigInt.from(100000), date);
    final person = await c.addPerson('Friend', '');
    for (final direction in ObligationDirection.values) {
      await c.addOpeningDebt(
        operationId: direction.name,
        personId: person,
        direction: direction,
        amount: BigInt.from(20000),
        date: date,
        dueDate: '2027-01-01',
      );
    }
    expect(c.state.accounts.values.single.balanceMinor, BigInt.from(100000));
    expect(c.state.personSummary(person).hasBothDirections, isTrue);
    expect(c.state.computeHomeTotals().netWorthMinor, BigInt.from(100000));
    await c.record(
      kind: MovementKind.lend,
      accountId: c.state.accounts.keys.single,
      personId: person,
      amount: BigInt.from(10000),
      date: date,
      dueDate: '2027-02-01',
      operationId: 'loan',
    );
    final saved = await c.database.loadLedgerState(
      vaultId: FinanceController.vaultId,
    );
    expect(saved.obligations['ob_loan']!.dueDate, '2027-02-01');
    final row = (await c.database.select(c.database.outboxTable).get())
        .singleWhere((o) => o.opId == 'loan');
    expect((jsonDecode(row.payloadJson) as Map)['dueDate'], '2027-02-01');
  });

  for (final large in [false, true]) {
    testWidgets(
      'create and partially pay a bill through real screens${large ? ' at 200% text' : ''}',
      (tester) async {
        tester.view.physicalSize = Size(large ? 320 : 420, 1000);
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
          'Bank',
          AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(large ? 2 : 1)),
              child: child!,
            ),
            home: BillsPage(controller: c),
          ),
        );
        await tester.tap(find.text('Add a bill'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('obligation-title')),
          'Internet bill',
        );
        await tester.enterText(
          find.byKey(const Key('obligation-amount')),
          '400',
        );
        await tester.ensureVisible(find.text('Review entry'));
        await tester.tap(find.text('Review entry'));
        await tester.pumpAndSettle();
        expect(c.state.obligations, isEmpty);
        await tester.tap(find.widgetWithText(FilledButton, 'Record'));
        await tester.pumpAndSettle();
        expect(
          c.state.obligations.values.single.remainingMinor,
          BigInt.from(40000),
        );
        expect(
          c.state.accounts.values.single.balanceMinor,
          BigInt.from(100000),
        );
        await tester.ensureVisible(find.text('Record payment'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Record payment'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('obligation-amount')),
          '150',
        );
        await tester.ensureVisible(find.text('Review entry'));
        await tester.tap(find.text('Review entry'));
        await tester.pumpAndSettle();
        expect(
          c.state.accounts.values.single.balanceMinor,
          BigInt.from(100000),
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Record'));
        await tester.pumpAndSettle();
        final saved = await c.database.loadLedgerState(
          vaultId: FinanceController.vaultId,
        );
        expect(saved.accounts.values.single.balanceMinor, BigInt.from(85000));
        expect(
          saved.obligations.values.single.remainingMinor,
          BigInt.from(25000),
        );
        expect(saved.computeHomeTotals().netWorthMinor, BigInt.from(60000));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'loan due date can be selected, removed, and reviewed without posting',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = await FinanceController.demo();
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => entryForm(
                  context,
                  c,
                  kind: MovementKind.lend,
                  personId: c.state.people.keys.first,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '100');
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(find.byKey(const Key('loan-due-date')));
        await tester.tap(find.byKey(const Key('loan-due-date')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Due · ${FinanceController.today()}'), findsOneWidget);
        if (i == 0) {
          await tester.tap(find.byTooltip('Remove due date'));
          await tester.pumpAndSettle();
          expect(find.text('Add due date (optional)'), findsOneWidget);
        }
      }
      final before = c.state.entries.length;
      await tester.ensureVisible(find.text('Review entry'));
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Due · ${FinanceController.today()}'),
        ),
        findsOneWidget,
      );
      expect(c.state.entries, hasLength(before));
      await tester.tap(find.widgetWithText(FilledButton, 'Record'));
      await tester.pumpAndSettle();
      expect(
        c.state.obligations.values.last.dueDate,
        FinanceController.today(),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
