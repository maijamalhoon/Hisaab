// Actual Flutter renders of the connected completion flows. Fictional data only.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/security/device_lock.dart';
import 'package:hisaab/security/secure_key_store.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/device_lock_gate.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:hisaab/ui/manage_records_page.dart';
import 'package:hisaab/ui/monthly_spending_card.dart';

class CaptureBio implements BiometricAccess {
  @override
  Future<bool> available() async => false;
  @override
  Future<bool> authenticate() async => false;
}

void main() {
  testWidgets('capture final connected workflows', (tester) async {
    tester.view.physicalSize = const Size(420, 980);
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
    final boundary = GlobalKey();
    Future<void> page(Widget home, {bool dark = false}) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: UniqueKey(),
            theme: hisaabTheme(dark ? Brightness.dark : Brightness.light),
            debugShowCheckedModeBanner: false,
            home: home,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('../docs/assets/completion/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await page(
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => entryForm(
              context,
              c,
              kind: MovementKind.recoverable,
              personId: c.state.people.keys.first,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('entry-amount')), '1200');
    await tester.enterText(find.byKey(const Key('recoverable-amount')), '800');
    await tester.pumpAndSettle();
    await capture('shared-expense');
    await tester.ensureVisible(find.text('Review entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review entry'));
    await tester.pumpAndSettle();
    await capture('shared-review');
    await page(ManageRecordsPage(controller: c), dark: true);
    await capture('manage-records-dark');
    final lock = DeviceLock(
      identity: 'render',
      store: InMemoryKeyStore(),
      biometrics: CaptureBio(),
    );
    await tester.runAsync(() async {
      await lock.load();
      await lock.configure('654321');
      lock.lock();
    });
    await page(
      DeviceLockGate(
        lock: lock,
        child: const Scaffold(body: Text('Protected records')),
      ),
      dark: true,
    );
    await capture('pin-lock-dark');
    await page(
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            MonthlySpendingCard(
              controller: c,
              month: FinanceController.today().substring(0, 7),
            ),
          ],
        ),
      ),
    );
    await capture('actual-spending');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    lock.dispose();
  });
}
