import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/hisaab_app.dart';

// Manual visual review artifact generator; not part of the default test suite.
void main() {
  testWidgets('render current Flutter UI for visual review', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final folder = Directory('../docs/assets/alpha-ui');
    await tester.runAsync(() async {
      for (final entry in {
        'Bricolage': 'assets/fonts/BricolageGrotesque.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      }.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(rootBundle.load(entry.value));
        await loader.load();
      }
      await folder.create(recursive: true);
    });
    final boundaryKey = GlobalKey();
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${folder.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull, reason: name);
    }

    final demo = await FinanceController.demo();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: HisaabApp(key: const ValueKey('demo'), controller: demo),
      ),
    );
    await capture('home');
    await tester.tap(find.byTooltip('Add a record'));
    await capture('money-actions');
    await tester.tap(find.text('Spent'));
    await capture('spent-form');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('People').last);
    await capture('people');
    await tester.tap(find.text('Money').last);
    await capture('money');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.tap(find.text('Home').last);
    await capture('home-dark');
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    final empty = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: HisaabApp(key: const ValueKey('welcome'), controller: empty),
      ),
    );
    await capture('welcome');
    await tester.pumpWidget(const SizedBox.shrink());
    await demo.close();
    demo.dispose();
    await empty.close();
    empty.dispose();
  });
}
