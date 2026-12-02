import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/budgets_page.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:hisaab/ui/manage_records_page.dart';
import 'package:hisaab/ui/shell.dart';

void main() {
  for (final size in const [
    Size(280, 640),
    Size(320, 568),
    Size(360, 640),
    Size(390, 844),
    Size(412, 915),
    Size(600, 960),
    Size(840, 1180),
    Size(844, 390),
  ]) {
    testWidgets(
      'core flows at ${size.width}x${size.height}, 200% text and safe areas',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);
        final c = await FinanceController.demo();
        addTearDown(() async {
          await c.close();
          c.dispose();
        });
        Future<void> page(Widget child) async {
          await tester.pumpWidget(
            MaterialApp(
              key: UniqueKey(),
              theme: hisaabTheme(Brightness.light),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: child,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await page(HisaabShell(controller: c));
        for (final tab in ['People', 'Money']) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: tab);
        }
        await tester.tap(find.byTooltip('Your space'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final child in <Widget>[
          AccountPage(controller: c, accountId: c.state.accounts.keys.first),
          PersonPage(controller: c, personId: c.state.people.keys.first),
          ActivityPage(controller: c),
          BudgetsPage(controller: c),
          ManageRecordsPage(controller: c),
        ]) {
          await page(child);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets(
    'rotating an open form with a keyboard retains the entered amount',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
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
                    entryForm(context, c, kind: MovementKind.expense),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('entry-amount')), '125.50');
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(640, 360);
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('entry-amount')))
            .controller!
            .text,
        '125.50',
      );
      await tester.ensureVisible(find.text('Review entry'));
      await tester.pumpAndSettle();
      expect(find.text('Review entry').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        c.state.entries.where((e) => e.kind == LedgerEntryKind.expense),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'tabs retain scroll and search; no-result filters have a recovery action',
    (tester) async {
      tester.view.physicalSize = const Size(390, 740);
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
          theme: hisaabTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: HisaabShell(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      final rootScroll = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(rootScroll, const Offset(0, -450));
      await tester.pumpAndSettle();
      final before = tester.state<ScrollableState>(rootScroll).position.pixels;
      expect(before, greaterThan(0));
      await tester.tap(find.text('People').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Ahsaan');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Money').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('People').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Ahsaan',
      );
      await tester.enterText(find.byType(TextField), 'no matching person');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Clear filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text('Sara'), findsOneWidget);
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(rootScroll).position.pixels,
        closeTo(before, .5),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
