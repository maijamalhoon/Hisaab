// Screen inventory renderer. Synthetic data; no hosted/native acceptance claim.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions, Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/auth/account_access.dart';
import 'package:hisaab/auth/account_gate.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/hisaab_app.dart';
import 'package:hisaab/security/device_lock.dart';
import 'package:hisaab/security/secure_key_store.dart';
import 'package:hisaab/sync/canonical_sync.dart';
import 'package:hisaab/ui/account_data_page.dart';
import 'package:hisaab/ui/backup_page.dart';
import 'package:hisaab/ui/budgets_page.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:hisaab/ui/device_lock_gate.dart';
import 'package:hisaab/ui/device_migration_page.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:hisaab/ui/manage_records_page.dart';
import 'package:hisaab/ui/money_actions.dart';
import 'package:hisaab/ui/reminder_form.dart';
import 'package:hisaab/ui/shell.dart';
import 'package:hisaab/ui/sync_page.dart';

class AuditAccess implements AccountAccess, GoogleAccess {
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
  @override
  Future<void> signInGoogle() async {}
}

class AuditBio implements BiometricAccess {
  @override
  Future<bool> available() async => false;
  @override
  Future<bool> authenticate() async => false;
}

class AuditMigrationTransport implements CanonicalTransport {
  static const owner = '11111111-1111-4111-8111-111111111111';
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async => {
    'status': request['action'] == 'pull' ? 'active' : 'ready',
    'ownerId': owner,
    'epoch': 1,
    'cursor': '0',
  };
}

class AuditTransport implements CanonicalTransport {
  AuditTransport(this.c);
  final FinanceController c;
  Map<String, dynamic>? canonical;
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async =>
      request['action'] == 'submit'
      ? {
          'status': 'review',
          'reason': 'This account changed on another device. Review your intended entry.',
        }
      : {
          'status': 'active',
          'cursor': '0',
          'epoch': 1,
          'state': canonical ?? LedgerCodec.encode(c.state),
        };
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets('audit actual screen inventory', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    const large = bool.fromEnvironment('HISAAB_AUDIT_LARGE');
    const requestedWidth = int.fromEnvironment('HISAAB_AUDIT_WIDTH');
    const requestedHeight = int.fromEnvironment('HISAAB_AUDIT_HEIGHT');
    final width = requestedWidth > 0
        ? requestedWidth.toDouble()
        : large
        ? 320.0
        : 420.0;
    final height = requestedHeight > 0
        ? requestedHeight.toDouble()
        : large
        ? 1000.0
        : 980.0;
    final viewportFolder = requestedWidth > 0
        ? 'viewport-${width.toInt()}x${height.toInt()}-${large ? 200 : 100}'
        : large
        ? 'large'
        : 'standard';
    const auditRun = String.fromEnvironment('HISAAB_AUDIT_RUN');
    final auditFolder = auditRun.isEmpty
        ? viewportFolder
        : '$auditRun/$viewportFolder';
    tester.view.physicalSize = Size(width, height);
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
    final empty = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    final lockStore = InMemoryKeyStore();
    final lock = DeviceLock(
      identity: 'audit',
      store: lockStore,
      biometrics: AuditBio(),
    );
    await lock.load();
    c.deviceLock = lock;
    final transport = AuditTransport(c);
    c.connectSync(transport, automatic: false);
    c.sync!.pause();
    await c.addBill(
      operationId: 'audit-bill',
      title: 'Internet',
      amount: BigInt.from(500000),
      date: FinanceController.today(),
    );
    await c.addAccount(
      'Long-term',
      AccountKind.invest,
      BigInt.from(2000000),
      FinanceController.today(),
    );
    final account = c.state.accounts.keys.first,
        person = c.state.people.keys.first;
    final bill = c.state.obligations.values.where((o) => o.isBill).firstOrNull;
    final entry = c.state.entries
        .where((e) => e.kind == LedgerEntryKind.expense)
        .first;
    final boundary = GlobalKey();
    final names = <String>[];
    Future<void> page(Widget home, {bool dark = false}) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: UniqueKey(),
            theme: hisaabTheme(dark ? Brightness.dark : Brightness.light),
            debugShowCheckedModeBanner: false,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(large ? 2 : 1),
                disableAnimations: large,
              ),
              child: child!,
            ),
            home: home,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File(
          '../../.review-tools/ux-audit/$auditFolder/$name.png',
        );
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      final verticalScrolls = tester
          .stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
          .where(
            (scroll) =>
                scroll.position.hasContentDimensions &&
                scroll.position.axis == Axis.vertical &&
                scroll.position.maxScrollExtent > 0,
          )
          .toList();
      if (verticalScrolls.isNotEmpty) {
        final scroll = verticalScrolls.last;
        await tester.drag(find.byWidget(scroll.widget), const Offset(0, -1800));
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$name scrolled');
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '../../.review-tools/ux-audit/$auditFolder/$name-bottom.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        scroll.position.jumpTo(0);
        await tester.pumpAndSettle();
      }
      names.add(name);
      debugPrint('CAPTURE $name');
    }

    Future<void> form(String name, void Function(BuildContext) open) async {
      await page(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => open(context),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await capture(name);
    }

    Future<void> reveal(Finder finder) async {
      for (
        var attempt = 0;
        finder.evaluate().isEmpty && attempt < 40;
        attempt++
      ) {
        final scroll = tester
            .stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
            .firstWhere((s) => s.position.axis == Axis.vertical);
        await tester.drag(find.byWidget(scroll.widget), const Offset(0, -200));
        await tester.pumpAndSettle();
      }
      expect(
        finder,
        findsWidgets,
        reason: 'Could not reveal the audited control',
      );
      await tester.ensureVisible(finder.first);
      await tester.pumpAndSettle();
    }

    Future<void> tapVisible(Finder finder) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await reveal(finder);
      expect(
        finder.first.hitTestable(),
        findsOneWidget,
        reason: 'Audited control must be reachable',
      );
      await tester.tap(finder.first);
      await tester.pumpAndSettle();
    }

    await page(
      EmailAccessPage(
        access: AuditAccess(),
        emailReady: true,
        onDeviceAlpha: () {},
      ),
    );
    await capture('email');
    await reveal(find.byKey(const Key('auth-email')));
    await tester.enterText(
      find.byKey(const Key('auth-email')),
      'test@example.com',
    );
    await tapVisible(find.text('Continue with email'));
    await capture('otp');
    await page(HisaabApp(controller: empty));
    await capture('welcome');
    await page(HisaabShell(controller: c));
    await capture('home');
    for (final tab in ['People', 'Money']) {
      await tester.tap(find.text(tab).last);
      await capture(tab.toLowerCase());
    }
    await tester.tap(find.byTooltip('Your space'));
    await capture('settings');
    await page(HisaabShell(controller: c), dark: true);
    await capture('home-dark');
    await tester.tap(find.text('Money').last);
    await capture('money-dark');
    for (final e in <String, Widget>{
      'people-empty': HisaabShell(controller: empty),
      'person': PersonPage(controller: c, personId: person),
      'account': AccountPage(controller: c, accountId: account),
      'bills': BillsPage(controller: c),
      'activity': ActivityPage(controller: c),
      'budgets': BudgetsPage(controller: c),
      'records': ManageRecordsPage(controller: c),
      'backup': BackupPage(controller: c),
      'sync': SyncPage(controller: c),
      'account-data': AccountDataPage(controller: c),
      'pin-settings': DeviceLockSettings(lock: lock),
    }.entries) {
      await page(e.value, dark: e.key == 'records' || e.key == 'pin-settings');
      if (e.key == 'people-empty') await tester.tap(find.text('People').last);
      await capture(e.key);
    }
    await page(ActivityPage(controller: c));
    await tapVisible(find.text('Groceries'));
    await capture('entry-detail');
    await page(BudgetsPage(controller: c));
    await tapVisible(find.text('Set limit'));
    await capture('budget-limit');
    await page(BudgetsPage(controller: c));
    await tapVisible(find.text('New category'));
    await capture('new-category');
    await form(
      'correct-entry',
      (ctx) => entryForm(ctx, c, kind: MovementKind.expense, correction: entry),
    );
    await form(
      'action-picker',
      (ctx) => chooseMoneyAction(ctx, hapticsEnabled: false),
    );
    await form('account-form', (ctx) => accountForm(ctx, c));
    await form('person-form', (ctx) => personForm(ctx, c));
    await form('profile', (ctx) => profileForm(ctx, c));
    await tapVisible(find.text('Choose avatar'));
    await capture('avatar-choices');
    await form(
      'edit-person',
      (ctx) => editRecordForm(ctx, c, c.state.people[person]!),
    );
    await form(
      'edit-account',
      (ctx) => editRecordForm(ctx, c, c.state.accounts[account]!),
    );
    await form(
      'edit-category',
      (ctx) => editRecordForm(ctx, c, c.state.categories.values.first),
    );
    await form('category-correction', (ctx) => recategorizeForm(ctx, c, entry));
    await form('bill-form', (ctx) => billForm(ctx, c));
    if (bill != null) {
      await form('bill-payment', (ctx) => billForm(ctx, c, billId: bill.id));
      await form(
        'bill-future-category',
        (ctx) => billCategoryForm(ctx, c, bill),
      );
      await form('write-off', (ctx) => writeOffForm(ctx, c, bill));
      await tester.enterText(find.byKey(const Key('write-off-amount')), '200');
      await tester.enterText(
        find.byKey(const Key('write-off-reason')),
        'Provider waived this part',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tapVisible(find.text('Review write-off'));
      expect(find.byType(AlertDialog), findsOneWidget);
      await capture('write-off-review');
    }
    await form('existing-debt', (ctx) => openingDebtForm(ctx, c, person));
    await form(
      'balance-correction',
      (ctx) => accountAdjustmentForm(ctx, c, account, valuation: false),
    );
    final invest = c.state.accounts.values
        .where((a) => a.kind == AccountKind.invest)
        .firstOrNull;
    if (invest != null) {
      await form(
        'investment-value',
        (ctx) => accountAdjustmentForm(ctx, c, invest.id, valuation: true),
      );
    }
    await form(
      'reminder',
      (ctx) => reminderForm(ctx, c, c.state.obligations.keys.first),
    );
    for (final kind in MovementKind.values) {
      await form(
        'entry-${kind.name}',
        (ctx) =>
            entryForm(ctx, c, kind: kind, accountId: account, personId: person),
      );
    }
    await tester.enterText(find.byKey(const Key('entry-amount')), '1200');
    await tester.ensureVisible(find.byKey(const Key('recoverable-amount')));
    await tester.enterText(find.byKey(const Key('recoverable-amount')), '800');
    await tester.ensureVisible(find.text('Review entry'));
    await tapVisible(find.text('Review entry'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await capture('shared-review');
    await tester.pumpWidget(const SizedBox.shrink());
    await (c.database.update(c.database.outboxTable))
        .write(const OutboxTableCompanion(status: Value('accepted')));
    transport.canonical = LedgerCodec.encode(c.state);
    await c.record(
      kind: MovementKind.expense,
      accountId: account,
      amount: BigInt.from(140000),
      date: FinanceController.today(),
    );
    c.sync!.resume();
    await c.sync!.run();
    await page(SyncPage(controller: c));
    await capture('sync-conflict');
    c.sync!.historyNeedsReview = true;
    c.sync!.error = CanonicalSync.historyReviewMessage;
    await page(SyncPage(controller: c));
    await capture('sync-history-review');
    c.sync!.historyNeedsReview = false;
    c.sync!.syncNotReady = true;
    c.sync!.error = 'Account sync is not enabled for this pilot account. Your device records are kept.';
    await page(SyncPage(controller: c));
    await capture('sync-not-enabled');
    c.sync!.syncNotReady = false;
    final migrationSource = await tester.runAsync(
      () => FinanceController.attach(HisaabDatabase(NativeDatabase.memory())),
    );
    final migrationTarget = await tester.runAsync(
      () => FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
        ownerIdentity: AuditMigrationTransport.owner,
        vaultIdentity: 'user-${AuditMigrationTransport.owner}-v1',
      ),
    );
    await tester.runAsync(() async {
      await migrationSource!.addAccount(
        'Original bank',
        AccountKind.bank,
        BigInt.from(1000000),
        '2026-11-30',
      );
      await migrationSource.addPerson('Ayesha', 'Friend');
      await migrationSource.record(
        kind: MovementKind.lend,
        accountId: migrationSource.state.accounts.keys.single,
        personId: migrationSource.state.people.keys.single,
        amount: BigInt.from(200000),
        date: '2026-12-01',
      );
    });
    await page(
      DeviceMigrationPage(
        onlineReady: true,
        accountLabel: 'owner@example.invalid',
        source: migrationSource!,
        target: migrationTarget!,
        transport: AuditMigrationTransport(),
        isCurrentOwner: (id) => id == AuditMigrationTransport.owner,
        onComplete: () async {},
        onSkip: () async {},
      ),
    );
    await capture('device-migration-intro');
    await tapVisible(find.text('Review device copy'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    expect(find.text('Review this copy'), findsOneWidget);
    await capture('device-migration-review');
    await page(
      DeviceMigrationPage(
        onlineReady: false,
        accountLabel: 'owner@example.invalid',
        source: migrationSource,
        target: migrationTarget,
        transport: AuditMigrationTransport(),
        isCurrentOwner: (id) => id == AuditMigrationTransport.owner,
        onComplete: () async {},
        onSkip: () async {},
      ),
    );
    await capture('device-migration-unavailable');
    migrationSource.deviceMigrationOwner = AuditMigrationTransport.owner;
    migrationSource.recoverySealed = true;
    await page(
      DeviceMigrationPage(
        onlineReady: true,
        accountLabel: 'owner@example.invalid',
        source: migrationSource,
        target: migrationTarget,
        transport: AuditMigrationTransport(),
        isCurrentOwner: (id) => id == AuditMigrationTransport.owner,
        onComplete: () async {},
        onSkip: () async {},
      ),
    );
    await capture('device-migration-pending');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await migrationSource.close();
      migrationSource.dispose();
      await migrationTarget.close();
      migrationTarget.dispose();
    });
    await lockStore.write(
      'hisaab_app_lock_audit',
      'policy',
      '{"version":1,"length":6,"salt":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","hash":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","failures":0,"until":0,"biometrics":false}',
    );
    await lock.load();
    await page(
      DeviceLockGate(
        lock: lock,
        child: const Scaffold(body: Text('Protected')),
      ),
      dark: true,
    );
    await capture('locked');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await c.close();
      c.dispose();
      await empty.close();
      empty.dispose();
      lock.dispose();
      await File('../../.review-tools/ux-audit/$auditFolder/inventory.txt')
          .writeAsString(names.join('\n'));
    });
  });
}
