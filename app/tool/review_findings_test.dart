// Audit specifications for 54ccf4d. Run explicitly; these document unresolved
// findings and are intentionally outside test/ until their fixes are implemented.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/sync/sync_service.dart';
import 'package:hisaab/ui/forms.dart';

BigInt units(int value) => BigInt.from(value) * BigInt.from(100);
LedgerState base({AccountKind kind = AccountKind.bank}) =>
    LedgerState.withDefaults()
        .upsertPerson(
          const Person(
            id: 'p',
            name: 'Existing person',
            avatarColorHex: '#A798FF',
            avatarSeed: 1,
          ),
        )
        .createAccount(
          accountId: 'a',
          opId: 'open',
          name: 'Bank',
          kind: kind,
          openingBalanceMinor: units(1000),
          openingDate: '2026-11-01',
        )
        .state;

class ReviewTransport implements SyncTransport {
  ReviewTransport({this.submitStatus = 'accepted', this.latest = '0'});
  final String submitStatus, latest;
  @override
  Future<Map<String, dynamic>> bootstrapVault({
    required String currencyCode,
  }) async => {};
  @override
  Future<Map<String, dynamic>> submitCommand({
    required String opId,
    required String commandKind,
    required Map<String, Object?> payload,
  }) async => {'status': submitStatus};
  @override
  Future<Map<String, dynamic>> pullChanges({
    required BigInt afterCursor,
    int limit = 100,
  }) async => {
    'status': 'active',
    'groups': <dynamic>[],
    'latest_cursor': latest,
  };
  @override
  Future<Map<String, dynamic>> requestAccountDeletion() async => {};
}

void main() {
  test(
    'R01 reversed payment must not permanently block reversing its loan',
    () {
      var s = base()
          .recordNewLoan(
            opId: 'loan',
            obligationId: 'o',
            personId: 'p',
            accountId: 'a',
            direction: ObligationDirection.receivable,
            amountMinor: units(200),
            effectiveDate: '2026-11-02',
          )
          .state;
      s = s
          .recordSettlement(
            opId: 'receipt',
            personId: 'p',
            accountId: 'a',
            direction: ObligationDirection.receivable,
            amountMinor: units(50),
            effectiveDate: '2026-11-03',
          )
          .state;
      s = s
          .reverseEntry(
            opId: 'undoReceipt',
            entryId: 'entry_receipt',
            effectiveDate: '2026-11-04',
          )
          .state;
      s = s
          .reverseEntry(
            opId: 'undoLoan',
            entryId: 'entry_loan',
            effectiveDate: '2026-11-04',
          )
          .state;
      expect(s.accounts['a']!.balanceMinor, units(1000));
      expect(s.obligations, isEmpty);
    },
  );
  test(
    'R02 reversing consumed income must not create negative cash silently',
    () {
      var s = base(kind: AccountKind.cash)
          .recordIncome(
            opId: 'income',
            accountId: 'a',
            amountMinor: units(100),
            effectiveDate: '2026-11-02',
          )
          .state;
      s = s
          .recordExpense(
            opId: 'spent',
            accountId: 'a',
            amountMinor: units(1100),
            effectiveDate: '2026-11-03',
          )
          .state;
      expect(
        () => s.reverseEntry(
          opId: 'undo',
          entryId: 'entry_income',
          effectiveDate: '2026-11-04',
        ),
        throwsA(isA<DomainValidationException>()),
      );
    },
  );
  test('R03 a new loan must reject an existing obligation identity', () {
    final s = base()
        .recordNewLoan(
          opId: 'first',
          obligationId: 'same',
          personId: 'p',
          accountId: 'a',
          direction: ObligationDirection.receivable,
          amountMinor: units(200),
          effectiveDate: '2026-11-02',
        )
        .state;
    expect(
      () => s.recordNewLoan(
        opId: 'second',
        obligationId: 'same',
        personId: 'p',
        accountId: 'a',
        direction: ObligationDirection.receivable,
        amountMinor: units(300),
        effectiveDate: '2026-11-03',
      ),
      throwsA(isA<DomainValidationException>()),
    );
  });
  test(
    'R04 generic loan settlement must not bypass bill spending recognition',
    () {
      final s = base()
          .createBill(
            opId: 'bill',
            billId: 'b',
            title: 'Food',
            amountMinor: units(100),
            createdDate: '2026-11-10',
            personId: 'p',
            defaultCategoryId: 'cat_food',
          )
          .state;
      expect(
        () => s.recordSettlement(
          opId: 'bypass',
          personId: 'p',
          accountId: 'a',
          direction: ObligationDirection.payable,
          amountMinor: units(100),
          effectiveDate: '2026-11-11',
          allocations: [
            PaymentAllocation(obligationId: 'b', amountMinor: units(100)),
          ],
        ),
        throwsA(isA<DomainValidationException>()),
      );
    },
  );
  test(
    'R05 an earlier total valuation must not replace the latest current value',
    () {
      var s = LedgerState.withDefaults()
          .createAccount(
            accountId: 'i',
            opId: 'open',
            name: 'Investment',
            kind: AccountKind.invest,
            openingBalanceMinor: units(100),
            openingDate: '2026-11-01',
          )
          .state;
      s = s
          .recordInvestmentValuation(
            opId: 'latest',
            accountId: 'i',
            newTotalValueMinor: units(200),
            effectiveDate: '2026-11-20',
          )
          .state;
      s = s
          .recordInvestmentValuation(
            opId: 'older',
            accountId: 'i',
            newTotalValueMinor: units(150),
            effectiveDate: '2026-11-10',
          )
          .state;
      expect(s.accounts['i']!.balanceMinor, units(200));
      expect(s.accounts['i']!.lastValuationDate, '2026-11-20');
    },
  );
  test('R06 this and future months must supersede this month override', () {
    var s = base().setBudgetLimit(
      ruleId: 'only',
      categoryId: 'cat_food',
      effectiveMonth: '2026-11',
      limitMinor: units(1500),
      applyToFutureMonths: false,
    );
    s = s.setBudgetLimit(
      ruleId: 'future',
      categoryId: 'cat_food',
      effectiveMonth: '2026-11',
      limitMinor: units(2000),
      applyToFutureMonths: true,
    );
    expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-11'), units(2000));
    expect(s.effectiveBudgetLimitForMonth('cat_food', '2026-12'), units(2000));
  });
  test(
    'R07 no delivered changes must not skip to the server high watermark',
    () async {
      final controller = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(controller.close);
      await SyncCoordinator(
        db: controller.database,
        transport: ReviewTransport(latest: '101'),
      ).syncVault(vaultId: FinanceController.vaultId);
      final meta = await controller.database
          .select(controller.database.vaultMetaTable)
          .getSingle();
      expect(meta.lastCursor, BigInt.zero);
    },
  );
  test('R08 a rejected server command must never be marked accepted', () async {
    final controller = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(controller.close);
    await controller.addAccount(
      'Bank',
      AccountKind.bank,
      units(1000),
      '2026-11-01',
    );
    await SyncCoordinator(
      db: controller.database,
      transport: ReviewTransport(submitStatus: 'rejected'),
    ).syncVault(vaultId: FinanceController.vaultId);
    final operation = await controller.database
        .select(controller.database.outboxTable)
        .getSingle();
    expect(operation.status, isNot('accepted'));
  });
  testWidgets(
    'R09 inline new person must be selected in the financial review',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(c.close);
      await c.addAccount(
        'Bank',
        AccountKind.bank,
        units(1000),
        FinanceController.today(),
      );
      await c.addPerson('Existing person', '');
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => entryForm(
                  context,
                  c,
                  kind: MovementKind.lend,
                  personId: c.state.people.keys.single,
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
      await tester.ensureVisible(find.text('Add someone'));
      await tester.tap(find.text('Add someone'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('person-name')),
        'New friend',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Add person'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add person'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Review entry'));
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Existing person'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('New friend'),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
