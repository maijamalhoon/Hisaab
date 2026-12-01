// Run explicitly to refresh visual review artifacts for local finance screens.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/budgets_page.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/shell.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('capture actual local-finance screens', (tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      for (final font in {
        'Bricolage': 'assets/fonts/BricolageGrotesque.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      }.entries) {
        await (FontLoader(
          font.key,
        )..addFont(rootBundle.load(font.value))).load();
      }
    });
    final c = await FinanceController.demo();
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    final date = FinanceController.today();
    await c.addBill(
      operationId: 'capture-bill',
      title: 'Internet bill',
      amount: BigInt.from(350000),
      date: date,
      dueDate: date,
      categoryId: 'cat_shopping',
    );
    await c.setBudget(
      operationId: 'capture-budget',
      categoryId: 'cat_food',
      month: date.substring(0, 7),
      limit: BigInt.from(500000),
      futureMonths: true,
    );
    await c.addAccount(
      'Long-term investment',
      AccountKind.invest,
      BigInt.from(2000000),
      date,
    );
    final investment = c.state.accounts.values
        .singleWhere((a) => a.kind == AccountKind.invest)
        .id;
    final boundaryKey = GlobalKey();
    final folder = Directory('../docs/assets/local-finance');
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        await folder.create(recursive: true);
        final frame = await boundary.toImage(pixelRatio: 2);
        final bytes = await frame.toByteData(format: ui.ImageByteFormat.png);
        await File('${folder.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        frame.dispose();
      });
      expect(tester.takeException(), isNull, reason: name);
    }

    Future<void> page(Widget child, {bool dark = false}) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: hisaabTheme(dark ? Brightness.dark : Brightness.light),
            home: child,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await page(BillsPage(controller: c));
    await capture('bills');
    await tester.tap(find.text('Add a bill'));
    await capture('add-bill');
    await page(BudgetsPage(controller: c));
    await capture('budgets');
    await tester.tap(find.text('Edit limit').first);
    await capture('budget-limit');
    await page(AccountPage(controller: c, accountId: investment));
    await capture('investment');
    await tester.tap(find.text('Update value'));
    await capture('valuation-form');
    await page(BillsPage(controller: c), dark: true);
    await capture('bills-dark');
    await page(HisaabShell(controller: c));
    await tester.tap(find.byTooltip('Your space'));
    await capture('appearance');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
