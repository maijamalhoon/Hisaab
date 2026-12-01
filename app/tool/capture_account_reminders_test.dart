// Actual Flutter reference renders. Uses fictional, in-memory records only.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/auth/account_access.dart';
import 'package:hisaab/auth/account_gate.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/monthly_spending_card.dart';
import 'package:hisaab/ui/reminder_form.dart';
import 'package:hisaab/ui/shell.dart';
import 'package:hisaab/ui/backup_page.dart';
import 'package:material_ui/material_ui.dart';

class RenderAccess implements AccountAccess {
  @override
  String? get userId => null;
  @override
  Stream<String?> get identities => const Stream.empty();
  @override
  Future<void> sendCode(String email) async {}
  @override
  Future<void> verifyCode(String email, String code) async {}
  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('render account screens and actual finance/reminder visuals', (
    tester,
  ) async {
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
    await c.addBill(
      operationId: 'renderbill',
      title: 'Internet bill',
      amount: BigInt.from(350000),
      date: FinanceController.today(),
    );
    final boundary = GlobalKey();
    Future<void> page(Widget child, {bool dark = false}) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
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

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final frame =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final data = await frame.toByteData(format: ui.ImageByteFormat.png);
        final folder = await Directory('../docs/assets/account-reminders')
            .create(recursive: true);
        await File('${folder.path}/$name.png')
            .writeAsBytes(data!.buffer.asUint8List());
        frame.dispose();
      });
      expect(tester.takeException(), isNull, reason: name);
    }

    await page(HisaabShell(controller: c));
    await capture('home');
    await page(
      Scaffold(
        appBar: AppBar(title: const Text('Monthly spending')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: MonthlySpendingCard(
            controller: c,
            month: FinanceController.today().substring(0, 7),
          ),
        ),
      ),
    );
    await capture('spending');
    await page(EmailAccessPage(access: RenderAccess(), onDeviceAlpha: () {}));
    await capture('email-setup');
    await page(
      EmailAccessPage(
        access: RenderAccess(),
        onDeviceAlpha: () {},
        emailReady: true,
      ),
    );
    await tester.enterText(
      find.byKey(const Key('auth-email')),
      'alex@example.test',
    );
    await tester.tap(find.text('Continue with email'));
    await capture('email-code');
    await page(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => reminderForm(context, c, 'bill_renderbill'),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await capture('reminder');
    await page(BackupPage(controller: c));
    await capture('backup');
    await page(BackupPage(controller: c), dark: true);
    await capture('backup-dark');
    tester.view.physicalSize = const Size(320, 800);
    await page(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: BackupPage(controller: c),
      ),
    );
    await capture('backup-large-text');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
