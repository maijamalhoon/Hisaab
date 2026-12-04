import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/hisaab_app.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:hisaab/ui/shell.dart';

void main() {
  testWidgets('People receive shortcut reviews and pays only that person', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await FinanceController.demo();
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    final target = controller.state.people.values.firstWhere(
      (p) => p.name == 'Ahsaan',
    );
    final before = controller.state.personSummary(target.id).owedToYouMinor;
    final others = {
      for (final p in controller.state.people.values.where(
        (p) => p.id != target.id,
      ))
        p.id: controller.state.personSummary(p.id).owedToYouMinor,
    };
    await tester.pumpWidget(
      MaterialApp(home: HisaabShell(controller: controller)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('People').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Receive').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('entry-amount')), '100');
    await tester.ensureVisible(find.text('Review entry'));
    await tester.tap(find.text('Review entry'));
    await tester.pumpAndSettle();
    expect(controller.state.personSummary(target.id).owedToYouMinor, before);
    await tester.tap(find.widgetWithText(FilledButton, 'Record'));
    await tester.pumpAndSettle();
    expect(
      controller.state.personSummary(target.id).owedToYouMinor,
      before - BigInt.from(10000),
    );
    for (final other in others.entries) {
      expect(
        controller.state.personSummary(other.key).owedToYouMinor,
        other.value,
      );
    }
    await tester.tap(find.byTooltip('Your space'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage records'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Your space'), findsOneWidget);
    expect(find.text('Profile & security'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('global add goes directly from intent to a reviewed expense', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    await controller.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(100000),
      FinanceController.today(),
    );
    await tester.pumpWidget(HisaabApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add a record'));
    await tester.pumpAndSettle();
    expect(find.text('What happened?'), findsOneWidget);
    expect(find.text('Record money'), findsNothing);
    await tester.tap(find.text('Spent'));
    await tester.pumpAndSettle();
    expect(find.text('Spent'), findsOneWidget);
    expect(
      controller.state.accounts.values.single.balanceMinor,
      BigInt.from(100000),
    );
    await tester.enterText(find.byKey(const Key('entry-amount')), '125');
    await tester.ensureVisible(find.text('Review entry'));
    await tester.tap(find.text('Review entry'));
    await tester.pumpAndSettle();
    expect(
      controller.state.accounts.values.single.balanceMinor,
      BigInt.from(100000),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Record'));
    await tester.pumpAndSettle();
    expect(
      controller.state.accounts.values.single.balanceMinor,
      BigInt.from(87500),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'action chooser and feedback settings remain usable with large text and reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = await FinanceController.demo();
      addTearDown(() async {
        await controller.close();
        controller.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: HisaabShell(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add a record'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add person'));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Add person'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('person-name')), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Your space'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(SwitchListTile, 'Touch feedback'),
      );
      await tester.tap(find.widgetWithText(SwitchListTile, 'Touch feedback'));
      await tester.pumpAndSettle();
      expect(controller.hapticsEnabled, isFalse);
      await tester.ensureVisible(find.text('Licences'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'populated destinations remain usable at 200% text on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = await FinanceController.demo();
      addTearDown(() async {
        await controller.close();
        controller.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 740),
              textScaler: TextScaler.linear(2),
            ),
            child: HisaabShell(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Initial populated Home');
      for (final tab in ['People', 'Money', 'Home']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'excess receipt requires reviewed split and uses the selected currency',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await controller.close();
        controller.dispose();
      });
      await controller.setCurrency('USD');
      await controller.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(1000000),
        FinanceController.today(),
      );
      await controller.addPerson('Sara', 'Friend');
      final account = controller.state.accounts.keys.single;
      final person = controller.state.people.keys.single;
      await controller.record(
        kind: MovementKind.lend,
        accountId: account,
        personId: person,
        amount: BigInt.from(100000),
        date: FinanceController.today(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => entryForm(
                  context,
                  controller,
                  kind: MovementKind.receive,
                  personId: person,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '1200');
      await tester.ensureVisible(find.text('Review entry'));
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('owed back'), findsNothing);
      expect(find.text('Extra · you owe'), findsOneWidget);
      expect(find.text(r'$200'), findsOneWidget);
      expect(
        controller.state.accounts[account]!.balanceMinor,
        BigInt.from(900000),
      );
      await tester.tap(find.text('Confirm split'));
      await tester.pumpAndSettle();
      expect(
        controller.state.accounts[account]!.balanceMinor,
        BigInt.from(1020000),
      );
      expect(
        controller.state.personSummary(person).youOweMinor,
        BigInt.from(20000),
      );
      expect(
        controller.state.computeHomeTotals().netWorthMinor,
        BigInt.from(1000000),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'person, loan, partial payment and history work through the actual UI',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      await controller.addAccount(
        'Bank',
        AccountKind.bank,
        BigInt.from(1000000),
        FinanceController.today(),
      );
      await tester.pumpWidget(HisaabApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('People').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add person').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('person-name')), 'Ahsaan');
      await tester.tap(find.widgetWithText(FilledButton, 'Add person').last);
      await tester.pumpAndSettle();
      expect(controller.state.people.values.single.name, 'Ahsaan');
      await tester.tap(find.text('Ahsaan').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('New loan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '2000');
      await tester.ensureVisible(find.text('Review entry'));
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Record'));
      await tester.pumpAndSettle();
      expect(
        controller.state.accounts.values.single.balanceMinor,
        BigInt.from(800000),
      );
      await tester.tap(find.text('Receive payment').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '500');
      await tester.ensureVisible(find.text('Review entry'));
      await tester.tap(find.text('Review entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Record'));
      await tester.pumpAndSettle();
      expect(
        controller.state.accounts.values.single.balanceMinor,
        BigInt.from(850000),
      );
      expect(
        controller.state.obligations.values.single.remainingMinor,
        BigInt.from(150000),
      );
      expect(
        controller.state.computeHomeTotals().netWorthMinor,
        BigInt.from(1000000),
      );
      expect(find.text('History'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await controller.close();
      controller.dispose();
    },
  );

  testWidgets('small phone and 200% text keep empty core destinations usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 740),
            textScaler: TextScaler.linear(2),
          ),
          child: HisaabShell(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final tab in ['People', 'Money', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
    controller.dispose();
  });

  testWidgets('draft cannot be dismissed accidentally', (tester) async {
    final controller = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => accountForm(context, controller),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('account-name')), 'My bank');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard this draft?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('My bank'), findsOneWidget);
    expect(controller.state.accounts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
    controller.dispose();
  });
}
