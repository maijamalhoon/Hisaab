import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/budgets_page.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/forms.dart';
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

  Future<void> tap(WidgetTester tester, String label) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  test('stale account and category snapshots create no mutations', () async {
    final c = await device();
    await c.addAccount(
      'Cash',
      AccountKind.cash,
      BigInt.zero,
      FinanceController.today(),
    );
    final account = c.state.accounts.values.single;
    final category = c.state.categories['cat_food']!;
    await c.editAccount(account.id, 'Latest cash', false);
    await c.editCategory(category.copyWith(name: 'Latest food'));
    final before = await c.database.select(c.database.outboxTable).get();
    final stale = throwsA(
      isA<DomainValidationException>().having(
        (e) => e.code,
        'code',
        'stale_edit',
      ),
    );
    await expectLater(
      c.editAccount(
        account.id,
        'Old draft',
        false,
        expectedRevision: account.revision,
      ),
      stale,
    );
    await expectLater(
      c.editCategory(category.copyWith(name: 'Old category draft')),
      stale,
    );
    expect(c.state.accounts[account.id]!.name, 'Latest cash');
    expect(c.state.categories[category.id]!.name, 'Latest food');
    expect(
      await c.database.select(c.database.outboxTable).get(),
      hasLength(before.length),
    );
  });

  for (final profile in [false, true]) {
    testWidgets(
      '${profile ? 'profile' : 'person'} keeps stale drafts and explicitly reloads the newest snapshot',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final a = await device(),
            b = await device(),
            server = FakeCanonicalServer();
        a.connectSync(server, automatic: false);
        b.connectSync(server, automatic: false);
        final id = await a.addPerson('Original person', 'Friend');
        await a.setProfile(name: 'Original profile', color: '#A798FF');
        await a.sync!.run();
        await b.sync!.run();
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
                  onPressed: () => profile
                      ? profileForm(context, b)
                      : editRecordForm(context, b, b.state.people[id]!),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tap(tester, 'Open');
        final save = profile ? 'Save profile' : 'Save changes';
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, save))
              .onPressed,
          isNull,
        );
        final field = profile
            ? find.byType(TextField).first
            : find.byType(TextFormField).first;
        await tester.enterText(field, 'Unsaved draft');
        Future<void> change(String name) async {
          if (profile) {
            await a.setProfile(name: name, color: '#EFA5CE', avatarSeed: 4);
          } else {
            await a.editPerson(a.state.people[id]!.copyWith(name: name));
          }
          await a.sync!.run();
          await b.sync!.run();
        }

        await change('Changed online');
        await tap(tester, save);
        expect(
          find.textContaining('changed on another device'),
          findsOneWidget,
        );
        expect(find.text('Unsaved draft'), findsOneWidget);
        expect(await b.database.select(b.database.outboxTable).get(), isEmpty);
        await tap(tester, 'Review latest details');
        await tap(tester, 'Keep draft');
        expect(find.text('Unsaved draft'), findsOneWidget);
        await tap(tester, 'Review latest details');
        // A second update arrives while the reload confirmation is open.
        await change('Newest online');
        await tap(tester, 'Load latest');
        expect(find.text('Newest online'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, save))
              .onPressed,
          isNull,
        );
        await tester.enterText(field, 'Reviewed final edit');
        await tap(tester, save);
        await b.sync!.run();
        expect(
          profile
              ? server.state.profile['name']
              : server.state.people[id]!.name,
          'Reviewed final edit',
        );
        expect(b.sync!.reviewCount, 0);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final existing in [false, true]) {
    testWidgets(
      'budget ${existing ? 'edit' : 'first limit'} detects live changes and reloads before retry',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final a = await device(),
            b = await device(),
            server = FakeCanonicalServer();
        a.connectSync(server, automatic: false);
        b.connectSync(server, automatic: false);
        final month = FinanceController.today().substring(0, 7);
        Future<void> onlineLimit(int amount) async {
          await a.setBudget(
            operationId: FinanceController.newId(),
            categoryId: 'cat_food',
            month: month,
            limit: BigInt.from(amount),
            futureMonths: true,
          );
          await a.sync!.run();
          await b.sync!.run();
        }

        if (existing) await onlineLimit(10000);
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
            home: BudgetsPage(controller: b),
          ),
        );
        final open = find.text(existing ? 'Edit limit' : 'Set limit').first;
        await tester.ensureVisible(open);
        await tester.pumpAndSettle();
        await tester.tap(open);
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('budget-limit')), '200');
        await onlineLimit(30000);
        await tap(tester, 'Save limit');
        expect(
          b.state.effectiveBudgetLimitForMonth('cat_food', month),
          BigInt.from(30000),
        );
        expect(find.text('200'), findsOneWidget);
        expect(
          find.textContaining('changed on another device'),
          findsOneWidget,
        );
        expect(await b.database.select(b.database.outboxTable).get(), isEmpty);
        await tap(tester, 'Review latest details');
        await tap(tester, 'Keep draft');
        expect(find.text('200'), findsOneWidget);
        await tap(tester, 'Review latest details');
        await onlineLimit(40000);
        await tap(tester, 'Load latest');
        expect(find.text('400'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('budget-limit')), '500');
        await tap(tester, 'Save limit');
        await b.sync!.run();
        expect(
          server.state.effectiveBudgetLimitForMonth('cat_food', month),
          BigInt.from(50000),
        );
        expect(b.sync!.reviewCount, 0);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final investment in [false, true]) {
    testWidgets(
      '${investment ? 'valuation' : 'balance correction'} cannot confirm a delta changed during review',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = await device();
        await c.addAccount(
          'Bank',
          investment ? AccountKind.invest : AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        final id = c.state.accounts.keys.single;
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
            home: AccountPage(controller: c, accountId: id),
          ),
        );
        await tap(tester, investment ? 'Update value' : 'Correct balance');
        await tester.enterText(
          find.byKey(const Key('adjustment-value')),
          '1200',
        );
        await tester.enterText(
          find.byKey(const Key('adjustment-note')),
          'Actual total',
        );
        await tap(tester, 'Review change');
        // Simulate a newly arrived valuation or movement while confirmation is open.
        if (investment) {
          await c.updateInvestment(
            operationId: FinanceController.newId(),
            accountId: id,
            value: BigInt.from(110000),
            date: FinanceController.today(),
          );
        } else {
          await c.record(
            kind: MovementKind.income,
            accountId: id,
            amount: BigInt.from(10000),
            date: FinanceController.today(),
          );
        }
        final count = c.state.entries.length;
        await tap(tester, 'Confirm');
        expect(c.state.accounts[id]!.balanceMinor, BigInt.from(110000));
        expect(c.state.entries, hasLength(count));
        expect(
          find.textContaining('changed on another device'),
          findsOneWidget,
        );
        expect(find.text('1200'), findsOneWidget);
        // Reopening review shows and confirms the new delta explicitly.
        await tap(tester, 'Review change');
        await tap(tester, 'Confirm');
        expect(c.state.accounts[id]!.balanceMinor, BigInt.from(120000));
        expect(c.state.entries.last.netWorthDeltaMinor, BigInt.from(10000));
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  test(
    'removed profile photo stays absent after reopening and profile resave',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'hisaab_profile_restart_',
      );
      final file = File('${folder.path}/vault.sqlite');
      var c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase(file)),
      );
      try {
        await c.setProfile(name: 'Me', color: '#A798FF');
        await c.close();
        c.dispose();
        c = await FinanceController.attach(
          HisaabDatabase(NativeDatabase(file)),
        );
        expect(c.profilePhoto, isNull);
        await c.setProfile(
          name: 'Renamed',
          color: c.profileColor,
          photo: c.profilePhoto,
        );
        expect(c.state.profile['name'], 'Renamed');
        expect(c.state.profile['photo'], isNull);
      } finally {
        await c.close();
        c.dispose();
        await folder.delete(recursive: true);
      }
    },
  );
}
