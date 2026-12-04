import 'dart:convert';
import 'dart:async';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/application/device_migration.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/ledger_commands.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/security/device_lock.dart';
import 'package:hisaab/security/secure_key_store.dart';
import 'package:hisaab/sync/canonical_sync.dart';
import 'package:hisaab/ui/device_migration_page.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/auth/account_gate.dart';

import 'account_access_test.dart' show FakeAccess;

const owner = '11111111-1111-4111-8111-111111111111';

class MigrationServer implements CanonicalTransport {
  LedgerState state = LedgerState.withDefaults();
  String? batch, commandsJson;
  int cursor = 0, posts = 0, calls = 0;
  bool loseAck = false;
  String? deletedOwner;
  void Function()? afterCommit;
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> r) async {
    calls++;
    if (deletedOwner != null) {
      return {
        'status': 'deleted',
        'ownerId': deletedOwner,
        'purgeDue': '2027-01-02T00:00:00Z',
      };
    }
    Map<String, dynamic> response(String status) => {
      'status': status,
      'ownerId': owner,
      'epoch': 1,
      'cursor': '$cursor',
      'state': LedgerCodec.encode(state),
      'batch': r['batch'],
    };
    if (r['action'] == 'pull') return response('active');
    final encoded = jsonEncode(r['commands']);
    if (batch == r['batch']) {
      if (encoded != commandsJson) throw StateError('Changed batch');
      return response('accepted');
    }
    if (cursor != 0) return response('target_not_empty');
    if (r['preview'] == true) return response('ready');
    var next = LedgerState.withDefaults();
    for (final c in r['commands'] as List) {
      next = LedgerCommands.apply(
        next,
        c['op'] as String,
        c['kind'] as String,
        c['payload'] as Map<String, dynamic>,
      ).state;
    }
    state = next;
    batch = r['batch'] as String;
    commandsJson = encoded;
    cursor = (r['commands'] as List).length;
    posts++;
    afterCommit?.call();
    if (loseAck) {
      loseAck = false;
      throw StateError('Lost response');
    }
    return response('accepted');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
  Future<
    ({
      FinanceController source,
      FinanceController target,
      MigrationServer server,
      DeviceMigration migration,
    })
  >
  fixture({String currency = 'PKR', bool autoClose = true}) async {
    final source = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    final target = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
      ownerIdentity: owner,
      vaultIdentity: 'user-$owner-v1',
    );
    if (autoClose) {
      addTearDown(() async {
        await source.close();
        source.dispose();
        await target.close();
        target.dispose();
      });
    }
    if (currency != 'PKR') await source.setCurrency(currency);
    await source.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(1000000),
      '2026-12-01',
    );
    await source.addPerson('A', 'Friend');
    await source.record(
      kind: MovementKind.lend,
      accountId: source.state.accounts.keys.single,
      personId: source.state.people.keys.single,
      amount: BigInt.from(200000),
      date: '2026-12-02',
    );
    final server = MigrationServer();
    final migration = DeviceMigration(
      source: source,
      target: target,
      transport: server,
      isCurrentOwner: (id) => id == owner,
    );
    return (
      source: source,
      target: target,
      server: server,
      migration: migration,
    );
  }

  test('preview preserves exact balances; accepted migration retains IDs and freezes the intact original', () async {
    final f = await fixture();
    final original = await f.source.database
        .select(f.source.database.outboxTable)
        .get();
    final preview = await f.migration.prepare();
    expect(
      preview.state.computeHomeTotals().bankAndCashMinor,
      BigInt.from(800000),
    );
    expect(f.server.posts, 0);
    expect(await f.source.database.preference('deviceMigrationClaim'), isNull);
    await f.migration.accept(preview);
    expect(f.server.posts, 1);
    expect(
      f.target.state.computeHomeTotals().netWorthMinor,
      BigInt.from(1000000),
    );
    final copied = await f.target.database
        .select(f.target.database.outboxTable)
        .get();
    expect(
      copied.map((r) => r.opId).toSet(),
      original.map((r) => r.opId).toSet(),
    );
    expect(copied.every((r) => r.status == 'accepted'), isTrue);
    expect(
      f.source.state.computeHomeTotals().bankAndCashMinor,
      BigInt.from(800000),
    );
    await expectLater(
      f.source.addPerson('Must not save', ''),
      throwsStateError,
    );
    final reopened = await FinanceController.attach(f.source.database);
    expect(reopened.recoverySealed, isTrue);
    expect(reopened.deviceMigrationOwner, owner);
    reopened.dispose();
  });
  test(
    'lost acknowledgement resumes the same batch without replaying money',
    () async {
      final f = await fixture();
      final first = await f.migration.prepare();
      f.server.loseAck = true;
      await expectLater(f.migration.accept(first), throwsStateError);
      expect(f.server.posts, 1);
      expect(f.target.state.hasFinancialRecords, isFalse);
      final retry = DeviceMigration(
        source: f.source,
        target: f.target,
        transport: f.server,
        isCurrentOwner: (id) => id == owner,
      );
      final second = await retry.prepare();
      expect(second.batch, first.batch);
      expect(second.alreadyOnline, isTrue);
      await retry.accept(second);
      expect(f.server.posts, 1);
      expect(f.target.state.entries.length, f.source.state.entries.length);
    },
  );
  test('changed preview or new target intent cannot freeze the source or send a batch', () async {
    final f = await fixture();
    final preview = await f.migration.prepare();
    (preview.commands.first['payload'] as Map)['name'] = 'Changed';
    await expectLater(f.migration.accept(preview), throwsStateError);
    expect(await f.source.database.preference('deviceMigrationClaim'), isNull);
    expect(f.server.posts, 0);
    final clean = await f.migration.prepare();
    await f.target.addAccount(
      'Other',
      AccountKind.bank,
      BigInt.one,
      '2026-12-01',
    );
    await expectLater(f.migration.accept(clean), throwsStateError);
    expect(await f.source.database.preference('deviceMigrationClaim'), isNull);
    expect(f.server.posts, 0);
  });
  test('identity switch/background after remote acceptance never projects into the wrong local vault', () async {
    final f = await fixture();
    final preview = await f.migration.prepare();
    f.server.afterCommit = f.migration.cancel;
    await expectLater(f.migration.accept(preview), throwsStateError);
    expect(f.server.posts, 1);
    expect(f.target.state.hasFinancialRecords, isFalse);
    expect(f.source.state.accounts.length, 1);
  });
  test('legacy currency metadata is normalized only after exact original replay proof', () async {
    final f = await fixture(currency: 'USD');
    final rows = await f.source.database
        .select(f.source.database.outboxTable)
        .get();
    for (final row in rows) {
      if (row.commandKind == 'set_currency') {
        await f.source.database.customStatement(
          'DELETE FROM outbox_table WHERE op_id=?',
          [row.opId],
        );
        continue;
      }
      final p = jsonDecode(row.payloadJson) as Map<String, dynamic>
        ..remove('_currency')
        ..remove('_expected');
      await f.source.database.customStatement(
        'UPDATE outbox_table SET payload_json=?,payload_hash=? WHERE op_id=?',
        [
          jsonEncode(p),
          HisaabDatabase.commandPayloadHash(row.commandKind, p),
          row.opId,
        ],
      );
    }
    final preview = await f.migration.prepare();
    await f.migration.accept(preview);
    expect(f.target.state.currencyCode, 'USD');
    expect(
      f.target.state.accounts.values.single.balanceMinor,
      BigInt.from(800000),
    );
  });
  test('source PIN and new target protection are enforced before moving financial records', () async {
    final f = await fixture();
    f.source.deviceLock = DeviceLock(
      identity: 'legacy-test',
      store: InMemoryKeyStore(),
    );
    f.target.deviceLock = DeviceLock(
      identity: 'target-test',
      store: InMemoryKeyStore(),
    );
    await f.source.deviceLock!.configure('123456');
    f.source.deviceLock!.lock();
    await expectLater(f.migration.prepare(), throwsStateError);
    await f.source.deviceLock!.verifyPin('123456');
    final preview = await f.migration.prepare();
    await expectLater(f.migration.accept(preview), throwsStateError);
    expect(f.server.posts, 0);
    await f.target.deviceLock!.configure('654321');
    await f.migration.accept(preview);
    expect(f.server.posts, 1);
  });

  test(
    'source edits or a different account claim invalidate a prepared copy',
    () async {
      final f = await fixture();
      final preview = await f.migration.prepare();
      await f.source.addPerson('New person', '');
      await expectLater(f.migration.accept(preview), throwsStateError);
      expect(f.server.posts, 0);
      expect(
        await f.source.database.preference('deviceMigrationClaim'),
        isNull,
      );
      await f.source.database.setPreference(
        'deviceMigrationClaim',
        jsonEncode({
          'owner': '22222222-2222-4222-8222-222222222222',
          'batch': preview.batch,
        }),
      );
      await expectLater(f.migration.prepare(), throwsStateError);
      expect(f.server.posts, 0);
    },
  );
  test('tampered operation history fails before any account request', () async {
    final f = await fixture();
    await f.source.database.customStatement(
      "UPDATE outbox_table SET payload_hash='changed'",
    );
    await expectLater(f.migration.prepare(), throwsStateError);
    expect(f.server.posts, 0);
    expect(await f.source.database.preference('deviceMigrationClaim'), isNull);
  });
  test(
    'exact money above JavaScript integer precision survives migration',
    () async {
      final f = await fixture();
      final amount = BigInt.parse('9007199254740993');
      await f.source.addAccount(
        'Exact',
        AccountKind.bank,
        amount,
        '2026-12-03',
      );
      final preview = await f.migration.prepare();
      await f.migration.accept(preview);
      expect(
        f.target.state.accounts.values
            .firstWhere((a) => a.name == 'Exact')
            .balanceMinor,
        amount,
      );
    },
  );
  test('verified deletion hides the associated original; a foreign response cannot erase it', () async {
    final f = await fixture();
    final preview = await f.migration.prepare();
    f.server.loseAck = true;
    await expectLater(f.migration.accept(preview), throwsStateError);
    f.server.deletedOwner = '22222222-2222-4222-8222-222222222222';
    await expectLater(f.migration.prepare(), throwsStateError);
    expect(f.source.accountDeleted, isFalse);
    expect(f.target.accountDeleted, isFalse);
    f.server.deletedOwner = owner;
    await expectLater(f.migration.prepare(), throwsStateError);
    expect(f.source.accountDeleted, isTrue);
    expect(f.source.state.hasFinancialRecords, isFalse);
    expect(f.target.accountDeleted, isTrue);
    expect(
      await f.source.database.preference('deviceMigrationClaim'),
      isNotNull,
    );
    expect(
      await const FlutterSecureStorage().read(key: 'hisaab.revoked.$owner'),
      'true',
    );
  });
  testWidgets('a late original-copy open cannot follow an account switch', (
    tester,
  ) async {
    final f = await fixture(autoClose: false);
    final api = FakeAccess()..current = owner;
    const other = '22222222-2222-4222-8222-222222222222';
    final second = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
      ownerIdentity: other,
      vaultIdentity: 'user-$other-v1',
    );
    final pending = Completer<FinanceController?>();
    var sourceRequested = false;
    await tester.pumpWidget(
      AccountGate(
        access: api,
        openVault: ({authenticatedOwnerId}) async =>
            authenticatedOwnerId == owner ? f.target : second,
        migrationSourceFactory: (id) {
          if (id != owner) return Future.value(null);
          sourceRequested = true;
          return pending.future;
        },
        migrationTransportFactory: (_) => f.server,
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(sourceRequested, isTrue);
    api.identify(other);
    await tester.pumpAndSettle();
    pending.complete(f.source);
    await tester.pumpAndSettle();
    expect(find.byType(DeviceMigrationPage), findsNothing);
    expect(find.text('Bank'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    var closed = false;
    unawaited(
      Future.wait([
        f.source.close(),
        f.target.close(),
        second.close(),
        api.events.close(),
      ]).then((_) {
        closed = true;
      }),
    );
    for (var i = 0; i < 50 && !closed; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    expect(
      closed,
      isTrue,
      reason: 'All stale account and source handles must close',
    );
  });
  testWidgets('identity access alone never enables financial migration', (
    tester,
  ) async {
    final f = await tester.runAsync(fixture);
    await tester.pumpWidget(
      MaterialApp(
        home: DeviceMigrationPage(
          source: f!.source,
          target: f.target,
          transport: f.server,
          isCurrentOwner: (id) => id == owner,
          onComplete: () async {},
          onSkip: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sync not enabled'), findsOneWidget);
    expect(find.text('Review device copy'), findsNothing);
    expect(f.server.calls, 0);
    expect(f.server.posts, 0);
    expect(
      await tester.runAsync(
        () => f.source.database.preference('deviceMigrationClaim'),
      ),
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final config in [
    (const Size(320, 568), 2.0),
    (const Size(740, 360), 1.0),
  ]) {
    testWidgets(
      'migration review and acceptance remain usable at ${config.$1}, text ${config.$2}',
      (tester) async {
        final f = await tester.runAsync(fixture);
        await tester.binding.setSurfaceSize(config.$1);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var completed = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: hisaabTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(config.$2)),
              child: child!,
            ),
            home: DeviceMigrationPage(
              onlineReady: true,
              source: f!.source,
              target: f.target,
              transport: f.server,
              isCurrentOwner: (id) => id == owner,
              onComplete: () async {
                completed = true;
              },
              onSkip: () async {},
            ),
          ),
        );
        final review = find.text('Review device copy');
        await tester.scrollUntilVisible(
          review,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(review);
        await tester.pumpAndSettle();
        await tester.tap(review);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Review this copy'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final accept = find.text('Move to account');
        await tester.scrollUntilVisible(
          accept,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(accept);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        expect(completed, isTrue);
        expect(f.server.posts, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
