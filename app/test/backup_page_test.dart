import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/backup_files.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/data/portable_backup.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/backup_page.dart';
import 'package:hisaab/ui/design.dart';

class MemoryFiles implements BackupFiles {
  String? picked;
  String? saved;
  bool cancel = false;
  @override
  Future<String?> pickBackup() async => picked;
  @override
  Future<bool> save(String name, String contents) async {
    if (cancel) return false;
    saved = contents;
    return true;
  }
}

void main() {
  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (ready()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    expect(
      ready(),
      true,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .join(' | '),
    );
  }

  testWidgets(
    'backup requires key acknowledgment; cancel never claims a save',
    (tester) async {
      final c = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await c.close();
        c.dispose();
      });
      final files = MemoryFiles()..cancel = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: BackupPage(controller: c, files: files),
        ),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save backup'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save backup').last,
            )
            .onPressed,
        isNull,
      );
      final key = tester
          .widget<SelectableText>(find.byType(SelectableText))
          .data!;
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save backup').last);
      await waitFor(
        tester,
        () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.text('Encrypted backup saved'), findsNothing);
      expect(files.saved, isNull);
      expect(key, startsWith('HISAAB1-'));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'restore previews before committing; wrong key keeps target empty',
    (tester) async {
      final previous = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = previous,
      );
      final source = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      final target = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(() async {
        await source.close();
        source.dispose();
        await target.close();
        target.dispose();
      });
      await source.addAccount(
        'Restored wallet',
        AccountKind.cash,
        BigInt.from(12500),
        FinanceController.today(),
      );
      final key = BackupCipher.newRecoveryKey();
      final files = MemoryFiles()
        ..picked = BackupCipher.seal(
          await source.portableBackup.snapshot(),
          key,
        );
      await tester.pumpWidget(
        MaterialApp(
          theme: hisaabTheme(Brightness.light),
          home: BackupPage(controller: target, files: files),
        ),
      );
      Future<void> unlock(String value) async {
        await tester.ensureVisible(
          find.widgetWithText(ListTile, 'Restore backup'),
        );
        await tester.tap(find.widgetWithText(ListTile, 'Restore backup'));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.enterText(find.byType(TextField), value);
        await tester.tap(find.text('Preview'));
        await waitFor(
          tester,
          () =>
              find.text('Your backup, ready').evaluate().isNotEmpty ||
              find
                  .text(
                    'The recovery key is incorrect or this backup is damaged.',
                  )
                  .evaluate()
                  .isNotEmpty,
        );
      }

      await unlock(BackupCipher.newRecoveryKey());
      expect(target.state.accounts, isEmpty);
      expect(
        find.text('The recovery key is incorrect or this backup is damaged.'),
        findsOneWidget,
      );
      await unlock(key);
      expect(find.text('Your backup, ready'), findsOneWidget);
      expect(target.state.accounts, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
      await waitFor(
        tester,
        () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      expect(
        target.state.accounts.values.single.balanceMinor,
        BigInt.from(12500),
      );
      expect(find.text('Your records are restored'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
