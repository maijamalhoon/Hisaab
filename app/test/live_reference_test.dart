import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:hisaab/ui/forms.dart';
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

  Future<void> tap(WidgetTester tester, String label) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Widget frame(Widget home) => MaterialApp(
    theme: hisaabTheme(Brightness.light),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: const TextScaler.linear(2),
        disableAnimations: true,
      ),
      child: child!,
    ),
    home: home,
  );
  for (final person in [false, true]) {
    testWidgets(
      'missing ${person ? 'person' : 'account'} route offers sync review',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = await device();
        await tester.pumpWidget(
          frame(
            person
                ? PersonPage(controller: c, personId: 'missing')
                : AccountPage(controller: c, accountId: 'missing'),
          ),
        );
        expect(find.text('Record unavailable'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tap(tester, 'Sync & review');
        expect(find.text('Record unavailable'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'rejected local account keeps its open adjustment draft and a usable parent route',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final a = await device(),
          b = await device(),
          server = FakeCanonicalServer();
      a.connectSync(server, automatic: false);
      await a.addAccount(
        'PKR bank',
        AccountKind.bank,
        BigInt.from(100000),
        FinanceController.today(),
      );
      await a.sync!.run();
      await b.setCurrency('USD');
      await b.addAccount(
        'Local dollars',
        AccountKind.bank,
        BigInt.from(100000),
        FinanceController.today(),
      );
      final id = b.state.accounts.keys.single;
      b.connectSync(server, automatic: false);
      await tester.pumpWidget(frame(AccountPage(controller: b, accountId: id)));
      await tap(tester, 'Correct balance');
      await tester.enterText(find.byKey(const Key('adjustment-value')), '1200');
      await tester.enterText(
        find.byKey(const Key('adjustment-note')),
        'Actual total',
      );
      await b.sync!.run();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1200'), findsOneWidget);
      expect(
        find.textContaining('This account is unavailable'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Review change'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tap(tester, 'Discard');
      expect(find.text('Record unavailable'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final duringReview in [false, true]) {
    testWidgets(
      'a reversed bill leaves its payment draft usable ${duringReview ? 'during review' : 'before review'}',
      (tester) async {
        final c = await device();
        await c.addAccount(
          'Bank',
          AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        await c.addBill(
          operationId: 'bill',
          title: 'Rent',
          amount: BigInt.from(10000),
          date: FinanceController.today(),
        );
        final bill = c.state.obligations.keys.single;
        final original = c.state.entries.last;
        await tester.pumpWidget(
          frame(
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => billForm(context, c, billId: bill),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tap(tester, 'Open');
        await tester.enterText(
          find.byKey(const Key('obligation-amount')),
          '50',
        );
        if (duringReview) await tap(tester, 'Review entry');
        await c.reverse(original.id, 'Added in error');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (duringReview) await tap(tester, 'Record');
        expect(c.state.obligations, isEmpty);
        expect(
          c.state.accounts.values.single.balanceMinor,
          BigInt.from(100000),
        );
        expect(find.text('50'), findsOneWidget);
        expect(
          find.textContaining('This bill is no longer available'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final category in [false, true]) {
    testWidgets(
      'archived ${category ? 'category' : 'account'} cannot change an already reviewed expense',
      (tester) async {
        final c = await device();
        await c.addAccount(
          'Bank',
          AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        final id = c.state.accounts.keys.single;
        await c.record(
          kind: MovementKind.expense,
          accountId: id,
          categoryId: 'cat_food',
          amount: BigInt.from(1000),
          date: FinanceController.today(),
        );
        final draft = c.state.entries.last;
        await tester.pumpWidget(
          frame(
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => entryForm(context, c, draft: draft),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tap(tester, 'Open');
        await tester.enterText(find.byKey(const Key('entry-amount')), '50');
        await tap(tester, 'Review entry');
        if (category) {
          await c.editCategory(
            c.state.categories['cat_food']!.copyWith(archived: true),
          );
        } else {
          await c.editAccount(id, 'Bank', true);
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final count = c.state.entries.length;
        await tap(tester, 'Record');
        expect(c.state.entries, hasLength(count));
        expect(c.state.accounts[id]!.balanceMinor, BigInt.from(99000));
        expect(
          find.textContaining(
            category
                ? 'Restore it or choose another category'
                : 'Unarchive it before recording',
          ),
          findsOneWidget,
        );
        expect(find.text('50'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'archiving the selected bill payment account keeps the draft and allows another account',
    (tester) async {
      final c = await device();
      await c.addAccount(
        'First',
        AccountKind.bank,
        BigInt.from(100000),
        FinanceController.today(),
      );
      final first = c.state.accounts.keys.single;
      await c.addAccount(
        'Second',
        AccountKind.bank,
        BigInt.from(100000),
        FinanceController.today(),
      );
      await c.addBill(
        operationId: 'bill',
        title: 'Rent',
        amount: BigInt.from(10000),
        date: FinanceController.today(),
      );
      final bill = c.state.obligations.keys.single;
      await tester.pumpWidget(
        frame(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => billForm(context, c, billId: bill),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tap(tester, 'Open');
      await tester.enterText(find.byKey(const Key('obligation-amount')), '50');
      await c.editAccount(first, 'First', true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('A selected account changed'), findsOneWidget);
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tap(tester, 'Second');
      await tap(tester, 'Review entry');
      await tap(tester, 'Record');
      expect(c.state.obligations[bill]!.remainingMinor, BigInt.from(5000));
      expect(c.state.accounts[first]!.balanceMinor, BigInt.from(100000));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
