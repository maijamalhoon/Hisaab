import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:hisaab/ui/manage_records_page.dart';

void main() {
  for (final kind in [MovementKind.recoverable, MovementKind.refund]) {
    testWidgets('${kind.name} records from the real form at 200% text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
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
        BigInt.from(1000000),
        FinanceController.today(),
      );
      final person = await c.addPerson('A', 'Friend');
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
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    entryForm(context, c, kind: kind, personId: person),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '1200');
      if (kind == MovementKind.recoverable) {
        await tester.ensureVisible(find.byKey(const Key('recoverable-amount')));
        await tester.enterText(
          find.byKey(const Key('recoverable-amount')),
          '800',
        );
      }
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('entry-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('entry-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Review entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (kind == MovementKind.recoverable) {
        expect(find.text('Your expense: Rs 400'), findsOneWidget);
        expect(find.text('Owed to you: Rs 800'), findsOneWidget);
      }
      await tester.ensureVisible(find.text('Record'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        c.state.entries.last.kind,
        kind == MovementKind.recoverable
            ? LedgerEntryKind.recoverableExpense
            : LedgerEntryKind.refund,
      );
      if (kind == MovementKind.recoverable) {
        expect(
          c.state.personSummary(person).owedToYouMinor,
          BigInt.from(80000),
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets(
    'manage records and profile stay usable with large text and reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();

      final c = await FinanceController.demo();
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: ManageRecordsPage(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.scrollUntilVisible(
        find.text('Categories'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      semantics.dispose();
    },
  );
  testWidgets(
    'transaction correction prefills usable amounts and keeps original history',
    (tester) async {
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
        '2026-12-01',
      );
      final account = c.state.accounts.keys.single;
      await c.record(
        kind: MovementKind.expense,
        accountId: account,
        amount: BigInt.from(20000),
        date: FinanceController.today(),
        categoryId: 'cat_food',
      );
      final original = c.state.entries.last;
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => entryForm(
                  context,
                  c,
                  kind: MovementKind.expense,
                  correction: original,
                ),
                child: const Text('Correct'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Correct'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('entry-amount')))
            .controller!
            .text,
        '200',
      );
      await tester.enterText(find.byKey(const Key('entry-amount')), '300');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Review entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(c.state.accounts[account]!.balanceMinor, BigInt.from(70000));
      expect(
        c.state.entries.firstWhere((e) => e.id == original.id).isReversed,
        true,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('open entry survives its selected account being archived', (
    tester,
  ) async {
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
      '2026-12-01',
    );
    final account = c.state.accounts.keys.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: hisaabTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => entryForm(
                context,
                c,
                kind: MovementKind.expense,
                accountId: account,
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
    await c.editAccount(account, 'Bank', true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text('A selected record changed. Choose again before saving.'),
      findsOneWidget,
    );
    expect(c.state.accounts[account]!.balanceMinor, BigInt.from(100000));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
