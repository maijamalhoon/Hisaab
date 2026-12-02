import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:hisaab/ui/avatar_catalog.dart';
import 'package:hisaab/ui/save_button.dart';
import 'package:hisaab/ui/sync_page.dart';

import 'support/fake_canonical_server.dart';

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
  testWidgets(
    'choose a circular illustrated avatar when creating and editing a person',
    (tester) async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => personForm(context, c),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('avatar-choice-3')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('person-name')), 'A');
      await tester.ensureVisible(find.text('Add person'));
      await tester.tap(find.text('Add person'));
      await tester.pumpAndSettle();
      expect(c.state.people.values.single.avatarSeed, 3);
      final person = c.state.people.values.single;
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.dark),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => editRecordForm(context, c, person),
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byType(ClipOval), findsWidgets);
      expect(find.byType(AvatarPortrait), findsWidgets);
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('avatar-choice-6')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(c.state.people[person.id]!.avatarSeed, 6);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'history distinguishes conflicts from pending and local records',
    (tester) async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      await c.addAccount(
        'Cash',
        AccountKind.cash,
        BigInt.from(100000),
        '2026-12-01',
      );
      await c.record(
        kind: MovementKind.expense,
        accountId: c.state.accounts.keys.single,
        amount: BigInt.from(10000),
        date: '2026-12-02',
      );
      final entry = c.state.entries.last.copyWith(
        syncStatus: SyncItemStatus.needsReview,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: Scaffold(
            body: EntryRow(controller: c, entry: entry),
          ),
        ),
      );
      expect(find.textContaining('Conflict'), findsOneWidget);
      expect(find.textContaining('Pending'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'reduced motion preserves save status without a looping spinner',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: [
                const HisaabEmblem(Icons.check_rounded),
                SaveButton(busy: true, label: 'Save', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saving…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('a successful pull never calls unresolved conflicts up to date', (
    tester,
  ) async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    final server = FakeCanonicalServer();
    c.connectSync(server, automatic: false);
    await c.addAccount(
      'Cash',
      AccountKind.cash,
      BigInt.from(100000),
      '2026-12-01',
    );
    await c.sync!.run();
    final account = c.state.accounts.keys.single;
    server.state = server.state.editAccount(
      account,
      name: 'Cash',
      archived: true,
    );
    await c.record(
      kind: MovementKind.expense,
      accountId: account,
      amount: BigInt.from(10000),
      date: '2026-12-02',
    );
    await c.sync!.run();
    expect(c.sync!.reviewCount, 1);
    await tester.pumpWidget(
      MaterialApp(
        theme: hisaabTheme(Brightness.light),
        home: SyncPage(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Review a change'), findsOneWidget);
    expect(find.text('Up to date'), findsNothing);
    await c.editAccount(account, 'Cash', false);
    await c.sync!.run();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Record a revised entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record a revised entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(c.sync!.reviewCount, 1);
    expect(c.state.accounts[account]!.balanceMinor, BigInt.from(100000));
    await tester.ensureVisible(find.text('Record a revised entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record a revised entry'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('entry-amount')), '50');
    await tester.ensureVisible(find.text('Review entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(c.sync!.reviewCount, 0);
    expect(await c.sync!.listReviews(), isEmpty);
    await c.sync!.run();
    expect(server.state.accounts[account]!.balanceMinor, BigInt.from(95000));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'a live incoming person edit cannot be overwritten by an open stale draft',
    (tester) async {
      final a = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      final b = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await a.close();
        a.dispose();
        await b.close();
        b.dispose();
      });
      final server = FakeCanonicalServer();
      a.connectSync(server, automatic: false);
      b.connectSync(server, automatic: false);
      final id = await a.addPerson('Original', 'Friend');
      await a.sync!.run();
      await b.sync!.run();
      final original = b.state.people[id]!;
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => editRecordForm(context, b, original),
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'My unsaved draft',
      );
      await a.editPerson(a.state.people[id]!.copyWith(name: 'Changed online'));
      await a.sync!.run();
      await b.sync!.run();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(b.state.people[id]!.name, 'Changed online');
      expect(find.textContaining('changed on another device'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'My unsaved draft',
      );
      expect(await b.database.select(b.database.outboxTable).get(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
