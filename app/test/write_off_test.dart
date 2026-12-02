import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_canonical_server.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  WidgetController.hitTestWarningShouldBeFatal = true;
  Future<FinanceController> device() async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    return c;
  }

  Future<String> setup(FinanceController c, String type) async {
    final date = FinanceController.today();
    await c.addAccount('Bank', AccountKind.bank, BigInt.from(100000), date);
    if (type == 'bill') {
      await c.addBill(
        operationId: 'bill',
        title: 'Rent',
        amount: BigInt.from(50000),
        date: date,
        categoryId: 'cat_food',
      );
    } else {
      final person = await c.addPerson('A', 'Friend');
      await c.addOpeningDebt(
        operationId: 'debt',
        personId: person,
        direction: type == 'receivable'
            ? ObligationDirection.receivable
            : ObligationDirection.payable,
        amount: BigInt.from(50000),
        date: date,
      );
    }
    return c.state.obligations.keys.single;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    for (var i = 0; find.text(label).evaluate().isEmpty && i < 20; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -220));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  for (final type in ['receivable', 'payable', 'bill']) {
    test(
      '$type write-off survives lost acknowledgment, other-device pull, restore and reversal',
      () async {
        final a = await device(),
            b = await device(),
            target = await device(),
            server = FakeCanonicalServer();
        final id = await setup(a, type);
        a.connectSync(server, automatic: false);
        b.connectSync(server, automatic: false);
        await a.sync!.run();
        await b.sync!.run();
        final original = b.state.obligations[id]!;
        final before = b.state.computeHomeTotals().netWorthMinor;
        await b.writeOff(
          operationId: 'waived',
          obligationId: id,
          expectedRevision: original.revision,
          amount: BigInt.from(20000),
          date: FinanceController.today(),
          reason: 'Agreed waiver',
        );
        final delta = type == 'receivable'
            ? BigInt.from(-20000)
            : BigInt.from(20000);
        expect(b.state.computeHomeTotals().netWorthMinor, before + delta);
        expect(
          b.state.accounts.values.single.balanceMinor,
          BigInt.from(100000),
        );
        expect(
          b.state.categorySpentForMonth(
            'cat_food',
            FinanceController.today().substring(0, 7),
          ),
          BigInt.zero,
        );
        server.loseResponse = true;
        await b.sync!.run();
        await b.sync!.run();
        await a.sync!.run();
        expect(
          server.state.entries.where(
            (e) => e.kind == LedgerEntryKind.forgiveness,
          ),
          hasLength(1),
        );
        expect(a.state.obligations[id]!.remainingMinor, BigInt.from(30000));
        final snapshot = await a.portableBackup.snapshot();
        await target.restoreBackup(
          await target.portableBackup.preview(snapshot),
        );
        expect(
          target.state.obligations[id]!.remainingMinor,
          BigInt.from(30000),
        );
        final writeOff = a.state.entries.last;
        await a.reverse(writeOff.id, 'Waiver cancelled');
        await a.sync!.run();
        await b.sync!.run();
        expect(b.state.obligations[id]!.remainingMinor, BigInt.from(50000));
        expect(b.state.computeHomeTotals().netWorthMinor, before);
        expect(
          b.state.accounts.values.single.balanceMinor,
          BigInt.from(100000),
        );
      },
    );

    for (final size in [const Size(320, 1000), const Size(844, 390)]) {
      testWidgets(
        '$type partial and full write-off reviewed at $size with 200% text',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final c = await device();
          final id = await setup(c, type);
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
              home: type == 'bill'
                  ? BillsPage(controller: c)
                  : PersonPage(
                      controller: c,
                      personId: c.state.people.keys.single,
                    ),
            ),
          );
          final before = c.state.computeHomeTotals().netWorthMinor;
          for (final amount in ['200', '300']) {
            await tap(tester, 'Write off');
            await tester.ensureVisible(
              find.byKey(const Key('write-off-amount')),
            );
            await tester.enterText(
              find.byKey(const Key('write-off-amount')),
              amount,
            );
            await tap(tester, 'Review write-off');
            expect(
              find.text('Add a reason for the write-off.'),
              findsOneWidget,
            );
            await tester.ensureVisible(
              find.byKey(const Key('write-off-reason')),
            );
            await tester.enterText(
              find.byKey(const Key('write-off-reason')),
              'Agreed waiver',
            );
            await tap(tester, 'Review write-off');
            expect(find.byType(AlertDialog), findsOneWidget);
            expect(
              find.textContaining(
                type == 'receivable'
                    ? 'No payment is received'
                    : 'No payment is sent',
              ),
              findsOneWidget,
            );
            expect(
              c.state.computeHomeTotals().netWorthMinor,
              amount == '200'
                  ? before
                  : before +
                        (type == 'receivable'
                            ? BigInt.from(-20000)
                            : BigInt.from(20000)),
            );
            await tap(tester, 'Edit');
            expect(find.text(amount), findsOneWidget);
            await tap(tester, 'Review write-off');
            await tap(tester, 'Record write-off');
            expect(tester.takeException(), isNull);
            await tester.pump(const Duration(seconds: 5));
            await tester.pumpAndSettle();
          }
          expect(c.state.obligations[id]!.isClosed, isTrue);
          expect(
            c.state.accounts.values.single.balanceMinor,
            BigInt.from(100000),
          );
          expect(
            c.state.entries.where((e) => e.kind == LedgerEntryKind.forgiveness),
            hasLength(2),
          );
          if (type == 'bill') {
            expect(find.text('Closed · includes write-off'), findsOneWidget);
            expect(find.text('Paid'), findsNothing);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  test(
    'offline duplicate write-offs conflict without reducing the debt twice',
    () async {
      final a = await device(),
          b = await device(),
          server = FakeCanonicalServer();
      final id = await setup(a, 'receivable');
      a.connectSync(server, automatic: false);
      b.connectSync(server, automatic: false);
      await a.sync!.run();
      await b.sync!.run();
      for (final c in [a, b]) {
        await c.writeOff(
          operationId: FinanceController.newId(),
          obligationId: id,
          expectedRevision: c.state.obligations[id]!.revision,
          amount: BigInt.from(40000),
          date: FinanceController.today(),
          reason: 'Agreed waiver',
        );
      }
      await a.sync!.run();
      await b.sync!.run();
      expect(server.state.obligations[id]!.remainingMinor, BigInt.from(10000));
      expect(b.state.obligations[id]!.remainingMinor, BigInt.from(10000));
      final review = (await b.sync!.listReviews()).single;
      expect(review.kind, 'forgive_obligation');
      expect(review.payload['amountMinor'], '40000');
      expect(b.state.accounts.values.single.balanceMinor, BigInt.from(100000));
    },
  );

  test(
    'write-offs reject invalid date, amount and reason atomically',
    () async {
      final c = await device();
      final id = await setup(c, 'receivable');
      final count = c.state.entries.length;
      for (final input in [
        (amount: 60000, date: FinanceController.today(), reason: 'Too much'),
        (amount: 10000, date: '1900-01-01', reason: 'Before debt'),
        (amount: 10000, date: FinanceController.today(), reason: ''),
        (amount: 10000, date: FinanceController.today(), reason: 'a' * 241),
      ]) {
        await expectLater(
          c.writeOff(
            operationId: FinanceController.newId(),
            obligationId: id,
            expectedRevision: c.state.obligations[id]!.revision,
            amount: BigInt.from(input.amount),
            date: input.date,
            reason: input.reason,
          ),
          throwsA(isA<DomainValidationException>()),
        );
      }
      expect(c.state.entries, hasLength(count));
      expect(c.state.obligations[id]!.remainingMinor, BigInt.from(50000));
    },
  );

  testWidgets(
    'a changed debt keeps the write-off draft until explicit reload and review',
    (tester) async {
      final c = await device();
      final id = await setup(c, 'receivable');
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: PersonPage(controller: c, personId: c.state.people.keys.single),
        ),
      );
      await tap(tester, 'Write off');
      await tester.enterText(find.byKey(const Key('write-off-amount')), '400');
      await tester.enterText(
        find.byKey(const Key('write-off-reason')),
        'Agreed waiver',
      );
      await tap(tester, 'Review write-off');
      await c.record(
        kind: MovementKind.receive,
        accountId: c.state.accounts.keys.single,
        personId: c.state.people.keys.single,
        amount: BigInt.from(20000),
        date: FinanceController.today(),
      );
      await tap(tester, 'Record write-off');
      expect(c.state.obligations[id]!.remainingMinor, BigInt.from(30000));
      expect(find.text('400'), findsOneWidget);
      expect(find.textContaining('changed on another device'), findsOneWidget);
      await tap(tester, 'Review latest details');
      await tap(tester, 'Keep draft');
      expect(find.text('400'), findsOneWidget);
      await tap(tester, 'Review latest details');
      await tap(tester, 'Load latest');
      await tester.enterText(find.byKey(const Key('write-off-amount')), '100');
      await tester.enterText(
        find.byKey(const Key('write-off-reason')),
        'Remaining waiver',
      );
      await tap(tester, 'Review write-off');
      await tap(tester, 'Record write-off');
      expect(c.state.obligations[id]!.remainingMinor, BigInt.from(20000));
      expect(c.state.accounts.values.single.balanceMinor, BigInt.from(120000));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
