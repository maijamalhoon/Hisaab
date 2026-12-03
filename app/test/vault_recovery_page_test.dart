import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/backup_files.dart';
import 'package:hisaab/data/portable_backup.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/backup_page.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/device_lock_gate.dart';
import 'package:hisaab/ui/vault_recovery_page.dart';

import 'support/recovery_fixtures.dart';

class RecoveryFiles implements BackupFiles {
  String? contents;
  @override
  Future<String?> pickBackup() async => contents;
  @override
  Future<bool> save(String name, String contents) async => true;
}

Future<void> waitForRecovery(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 240; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (ready()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }
  expect(
    ready(),
    isTrue,
    reason: tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .join(' | '),
  );
}

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
  setUp(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDown(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  testWidgets(
    'Forgot PIN reviews a backup and requires confirmation and a new PIN at 200 percent text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const capture = String.fromEnvironment('HISAAB_RECOVERY_CAPTURE');
      if (capture.isNotEmpty) {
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
      }
      final f = RecoveryVaultFixture();
      await f.initialize();
      addTearDown(() => tester.runAsync(f.close));
      await f.original.addAccount(
        'A very long everyday bank account',
        AccountKind.bank,
        BigInt.parse('9007199254740993'),
        '2026-12-01',
      );
      final key = BackupCipher.newRecoveryKey();
      final files = RecoveryFiles()
        ..contents = BackupCipher.seal(
          await f.original.portableBackup.snapshot(),
          key,
        );
      final recovery = f.recovery();
      FinanceController? accepted;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: hisaabTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: DeviceLockGate(
              lock: f.original.deviceLock!,
              recoveryBuilder: (onCancel) => VaultRecoveryPage(
                original: f.original,
                files: files,
                recoveryFactory: () => recovery,
                onCancel: onCancel,
                onRecovered: (copy) async => accepted = copy,
                onReopen: () async {},
              ),
              child: const Text('PRIVATE ORIGINAL'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('PRIVATE ORIGINAL'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Forgot PIN'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forgot PIN'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Use backup and key'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use backup and key'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), key);
      await tester.ensureVisible(find.text('Review backup'));
      await tester.tap(find.text('Review backup'));
      await waitForRecovery(
        tester,
        () => find.text('Review backup copy').evaluate().isNotEmpty,
      );
      expect(find.text('PRIVATE ORIGINAL'), findsNothing);
      expect(accepted, isNull);
      expect(f.original.recoverySealed, isTrue);
      expect(tester.takeException(), isNull);
      if (capture.isNotEmpty) {
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final frame = await render.toImage(pixelRatio: 2);
          final bytes = await frame.toByteData(format: ui.ImageByteFormat.png);
          final output = File(capture);
          await output.parent.create(recursive: true);
          await output.writeAsBytes(bytes!.buffer.asUint8List());
          frame.dispose();
        });
      }
      await tester.scrollUntilVisible(
        find.byType(CheckboxListTile),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      Finder field(String label) => find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == label,
      );
      await tester.scrollUntilVisible(
        field('New PIN'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(field('New PIN'), '654321');
      await tester.scrollUntilVisible(
        field('Confirm PIN'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(field('Confirm PIN'), '654321');
      await tester.scrollUntilVisible(
        find.text('Use recovered copy'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use recovered copy'));
      await waitForRecovery(tester, () => accepted != null);
      expect(
        accepted!.state.accounts.values.single.balanceMinor,
        BigInt.parse('9007199254740993'),
      );
      expect(accepted!.deviceLock!.enabled, isTrue);
      expect(f.original.deviceLock!.locked, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'backup finishing after focus loss cannot display recovered private records',
    (tester) async {
      final f = RecoveryVaultFixture();
      await f.initialize();
      addTearDown(() => tester.runAsync(f.close));
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await f.original.addAccount(
        'PRIVATE SAVED COPY',
        AccountKind.bank,
        BigInt.from(10000),
        '2026-12-01',
      );
      final key = BackupCipher.newRecoveryKey();
      final files = RecoveryFiles()
        ..contents = BackupCipher.seal(
          await f.original.portableBackup.snapshot(),
          key,
        );
      final recovery = f.recovery();
      await tester.pumpWidget(
        MaterialApp(
          home: VaultRecoveryPage(
            original: f.original,
            files: files,
            recoveryFactory: () => recovery,
            onCancel: () {},
            onRecovered: (_) async {
              fail('Background recovery must not publish');
            },
            onReopen: () async {},
          ),
        ),
      );
      await tester.tap(find.text('Use backup and key'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), key);
      await tester.tap(find.text('Review backup'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await waitForRecovery(
        tester,
        () =>
            recovery.preview != null &&
            find.byType(LinearProgressIndicator).evaluate().isEmpty,
      );
      await tester.pump();
      expect(find.text('PRIVATE SAVED COPY'), findsNothing);
      expect(find.text('Review backup copy'), findsNothing);
      expect(find.text('Start again'), findsOneWidget);
      expect(
        (await f.registry.read(recoveryOwner)).active.id,
        f.original.deviceVaultId,
      );
      await tester.runAsync(recovery.cancel);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'locked-copy backup dialogs stay behind that copy lock after backgrounding',
    (tester) async {
      final f = RecoveryVaultFixture();
      await f.initialize();
      addTearDown(() => tester.runAsync(f.close));
      f.original.deviceLock!.unlocked = true;
      final inner = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          home: DeviceLockGate(
            lock: f.original.deviceLock!,
            child: Navigator(
              key: inner,
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => BackupPage(
                  controller: f.original,
                  files: RecoveryFiles(),
                  allowLockedCopies: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save backup'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Keep your recovery key'), findsOneWidget);
      expect(inner.currentState!.canPop(), isTrue);
      f.original.deviceLock!.lock();
      await tester.pumpAndSettle();
      expect(find.text('Keep your recovery key'), findsNothing);
      expect(find.text('Your space is locked.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
