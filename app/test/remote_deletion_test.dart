import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/data/portable_backup.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/sync/canonical_sync.dart';
import 'package:hisaab/hisaab_app.dart';
import 'package:hisaab/ui/detail_pages.dart';
import 'package:material_ui/material_ui.dart';

import 'payment_reminders_test.dart' show FakeDelivery;
import 'support/fake_canonical_server.dart';

const owner = 'b38680f6-91b5-4c5d-8cb0-afc5078195df';
const photo =
    'data:image;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jCioAAAAASUVORK5CYII=';

class DeletingTransport implements CanonicalTransport {
  DeletingTransport(this.deleteOnCall);
  final int deleteOnCall;
  final server = FakeCanonicalServer();
  int calls = 0;
  Object? failure;
  String confirmedOwner = owner;
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async {
    calls++;
    if (failure != null) throw failure!;
    if (request['action'] == 'delete') return {'status': 'deleting'};
    if (calls >= deleteOnCall) {
      return {
        'status': 'deleted',
        'ownerId': confirmedOwner,
        'purgeDue': DateTime.now()
            .add(const Duration(days: 30))
            .toIso8601String(),
      };
    }
    return server.call(request);
  }
}

class RetryingDelivery extends FakeDelivery {
  bool failCancellation = false;
  bool deletionMarkerSeen = false;
  @override
  Future<void> cancelAll() async {
    deletionMarkerSeen =
        await const FlutterSecureStorage().read(key: 'hisaab.revoked.$owner') ==
        'true';
    if (failCancellation) throw StateError('Synthetic native failure');
    await super.cancelAll();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FinanceController c;
  late RetryingDelivery delivery;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    delivery = RetryingDelivery();
    c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
      vaultIdentity: 'user-$owner-v1',
      ownerIdentity: owner,
      reminderDelivery: delivery,
    );
    await c.addAccount(
      'Private bank',
      AccountKind.bank,
      BigInt.from(120000),
      '2026-12-02',
    );
    await c.addPerson('Sara', 'Friend', photo: photo);
    await c.setProfile(name: 'Private name', color: '#A798FF', photo: photo);
    await c.addBill(
      operationId: 'bill',
      title: 'Private bill',
      amount: BigInt.from(80000),
      date: '2026-12-02',
    );
    await c.setReminder(
      'bill_bill',
      DateTime.now().add(const Duration(days: 1)),
    );
  });
  tearDown(() async {
    await c.close();
    c.dispose();
  });

  // Four pending commands make the final pull the sixth transport call.
  for (final phase in [1, 2, 6]) {
    test(
      'verified deletion at sync call $phase clears private data and stops uploads',
      () async {
        final transport = DeletingTransport(phase);
        c.connectSync(transport, automatic: false);
        await c.sync!.run();
        expect(c.accountDeleted, isTrue);
        expect(c.sync!.requiresSignIn, isTrue);
        expect(c.state.accounts, isEmpty);
        expect(c.state.people, isEmpty);
        expect(c.profileName, isEmpty);
        expect(c.profilePhoto, isNull);
        expect(delivery.scheduled, isEmpty);
        final db = c.database;
        for (final table in db.allTables.where(
          (t) => t.actualTableName != 'vault_meta_table',
        )) {
          expect(
            await db
                .customSelect(
                  'SELECT count(*) AS n FROM "${table.actualTableName}"',
                )
                .getSingle()
                .then((r) => r.read<int>('n')),
            0,
            reason: table.actualTableName,
          );
        }
        expect(
          (await db.select(db.vaultMetaTable).getSingle()).vaultStatus,
          'deleted',
        );
        expect(
          await const FlutterSecureStorage().read(key: 'hisaab.revoked.$owner'),
          'true',
        );
        c.sync!.resume();
        await c.sync!.run();
        expect(transport.calls, phase);
        await expectLater(c.addPerson('Again', ''), throwsStateError);
        await expectLater(
          FinanceController.attach(
            db,
            vaultIdentity: c.activeVaultId,
            ownerIdentity: owner,
          ),
          throwsStateError,
        );
      },
    );
  }

  test('ordinary session expiry and mismatched deletion never erase device records', () async {
    final transport = DeletingTransport(1)..failure = SyncAccessRequired();
    c.connectSync(transport, automatic: false);
    await c.sync!.run();
    expect(c.accountDeleted, isFalse);
    expect(c.state.people, hasLength(1));
    expect(delivery.scheduled, isNotEmpty);
    transport.failure = null;
    transport.confirmedOwner = 'another-owner';
    await c.sync!.run();
    expect(c.accountDeleted, isFalse);
    expect(c.state.accounts, hasLength(1));
    expect(await c.database.select(c.database.outboxTable).get(), hasLength(4));
  });

  test(
    'explicit account deletion uses the same durable local cleanup',
    () async {
      final saved = await c.portableBackup.snapshot();
      c.connectSync(DeletingTransport(1), automatic: false);
      await c.deleteAccount();
      expect(c.accountDeleted, isTrue);
      expect(c.profilePhoto, isNull);
      expect(delivery.scheduled, isEmpty);
      expect(delivery.deletionMarkerSeen, isTrue);
      expect(await c.database.select(c.database.outboxTable).get(), isEmpty);
      final preview = await c.portableBackup.preview(saved);
      await expectLater(
        c.portableBackup.restore(preview),
        throwsA(isA<BackupProblem>()),
      );
    },
  );
  test('native cancellation failure still clears finance and retries reminder cleanup', () async {
    delivery.failCancellation = true;
    c.connectSync(DeletingTransport(1), automatic: false);
    await c.sync!.run();
    expect(c.accountDeleted, isTrue);
    expect(await c.database.select(c.database.peopleTable).get(), isEmpty);
    expect(await c.database.select(c.database.outboxTable).get(), isEmpty);
    expect(delivery.scheduled, isNotEmpty);
    delivery.failCancellation = false;
    await c.sync!.run();
    expect(delivery.scheduled, isEmpty);
    expect(c.sync!.error, isNull);
  });

  testWidgets(
    'verified deletion unmounts private routes at 320px and 200% text',
    (tester) async {
      final previousHitPolicy = WidgetController.hitTestWarningShouldBeFatal;
      WidgetController.hitTestWarningShouldBeFatal = true;
      addTearDown(
        () => WidgetController.hitTestWarningShouldBeFatal = previousHitPolicy,
      );
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var signedOut = false;
      c.connectSync(DeletingTransport(1), automatic: false);
      await tester.pumpWidget(
        HisaabApp(
          controller: c,
          onSignOut: () async {
            signedOut = true;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Money').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Private bank'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Private bank'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountPage), findsOneWidget);
      await tester.runAsync(c.sync!.run);
      await tester.pumpAndSettle();
      expect(find.text('Account deleted'), findsOneWidget);
      expect(find.text('Private bank'), findsNothing);
      await tester.tap(find.text('Return to sign in'));
      await tester.pump();
      expect(signedOut, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
