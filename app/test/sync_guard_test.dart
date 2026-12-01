// Reproduced audit defects promoted to normal regressions. The sync scaffold
// stays disconnected: these checks establish guards, not a working sync engine.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/sync/sync_service.dart';

BigInt units(int value) => BigInt.from(value) * BigInt.from(100);

class ReviewTransport implements SyncTransport {
  ReviewTransport({
    this.submitStatus = 'accepted',
    this.latest = '0',
    this.groups = const [],
    this.epoch = 1,
  });
  final String? submitStatus;
  final String latest;
  final List<Map<String, Object?>> groups;
  final int epoch;
  @override
  Future<Map<String, dynamic>> bootstrapVault({
    required String currencyCode,
  }) async => {};
  @override
  Future<Map<String, dynamic>> submitCommand({
    required String opId,
    required String commandKind,
    required Map<String, Object?> payload,
  }) async => {'status': submitStatus};
  @override
  Future<Map<String, dynamic>> pullChanges({
    required BigInt afterCursor,
    int limit = 100,
  }) async => {
    'status': 'active',
    'groups': groups,
    'latest_cursor': latest,
    'restore_epoch': epoch,
  };
  @override
  Future<Map<String, dynamic>> requestAccountDeletion() async => {};
}

void main() {
  test(
    'R07 no delivered changes must not skip to the server high watermark',
    () async {
      final controller = await FinanceController.attach(
        HisaabDatabase(NativeDatabase.memory()),
      );
      addTearDown(controller.close);
      await SyncCoordinator(
        db: controller.database,
        transport: ReviewTransport(latest: '101'),
      ).syncVault(vaultId: FinanceController.vaultId);
      final meta = await controller.database
          .select(controller.database.vaultMetaTable)
          .getSingle();
      expect(meta.lastCursor, BigInt.zero);
    },
  );
  test('R08 a rejected server command must never be marked accepted', () async {
    final controller = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(controller.close);
    await controller.addAccount(
      'Bank',
      AccountKind.bank,
      units(1000),
      '2026-11-01',
    );
    await SyncCoordinator(
      db: controller.database,
      transport: ReviewTransport(submitStatus: 'rejected'),
    ).syncVault(vaultId: FinanceController.vaultId);
    final operation = await controller.database
        .select(controller.database.outboxTable)
        .getSingle();
    expect(operation.status, isNot('accepted'));
  });

  for (final status in [null, 'unknown']) {
    test(
      'missing or unknown command status retains dependent operations',
      () async {
        final c = await FinanceController.attach(
          HisaabDatabase(NativeDatabase.memory()),
        );
        addTearDown(c.close);
        await c.addAccount('Bank', AccountKind.bank, units(100), '2026-11-01');
        await c.addPerson('Sara', 'Friend');
        final result = await SyncCoordinator(
          db: c.database,
          transport: ReviewTransport(submitStatus: status),
        ).syncVault(vaultId: FinanceController.vaultId);
        expect(result.error, isNotNull);
        expect(result.pushedCount, 0);
        final pending = await c.database.select(c.database.outboxTable).get();
        expect(pending, hasLength(2));
        expect(pending.every((op) => op.status == 'pending'), isTrue);
      },
    );
  }

  test('unimplemented server groups and changed restoration epoch do not checkpoint progress', () async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
    );
    addTearDown(c.close);
    for (final transport in [
      ReviewTransport(
        latest: '9',
        groups: [
          {
            'cursor': '1',
            'payload': {'mustNotBeDiscarded': true},
          },
        ],
      ),
      ReviewTransport(epoch: 2),
    ]) {
      final result = await SyncCoordinator(
        db: c.database,
        transport: transport,
      ).syncVault(vaultId: FinanceController.vaultId);
      expect(result.error, isNotNull);
      expect(result.pulledGroups, 0);
      final meta = await c.database
          .select(c.database.vaultMetaTable)
          .getSingle();
      expect(meta.lastCursor, BigInt.zero);
      expect(meta.restoreEpoch, 1);
      expect(
        (await c.database.select(c.database.ledgerEntriesTable).get()),
        isEmpty,
      );
    }
  });
}
