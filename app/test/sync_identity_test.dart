import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/sync/canonical_sync.dart';

import 'support/recovery_fixtures.dart';
import 'support/fake_canonical_server.dart';

class ForeignResponse implements CanonicalTransport {
  final server = FakeCanonicalServer();
  bool foreignPull = true;
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async => {
    ...await server.call(request),
    'ownerId': request['action'] == 'pull' && !foreignPull
        ? recoveryOwner
        : recoveryOther,
  };
}

void main() {
  test(
    'server admission refusal preserves identity and has its own sync state',
    () async {
      final f = RecoveryAuthFixture();
      await f.initialize();
      addTearDown(f.close);
      final transport = SupabaseCanonicalTransport(
        f.main,
        ownerId: recoveryOwner,
      );
      f.functionStatus = 503;
      await expectLater(
        transport.call({'action': 'pull'}),
        throwsA(isA<SyncAdmissionRequired>()),
      );
      f.functionStatus = 403;
      f.functionCode = 'pilot_access';
      await expectLater(
        transport.call({'action': 'pull'}),
        throwsA(isA<SyncAdmissionRequired>()),
      );
      expect(f.main.auth.currentUser!.id, recoveryOwner);
    },
  );
  test(
    'a transport belongs to its vault owner before any financial request',
    () async {
      final f = RecoveryAuthFixture();
      await f.initialize();
      addTearDown(f.close);
      final transport = SupabaseCanonicalTransport(
        f.main,
        ownerId: recoveryOther,
      );
      await expectLater(
        transport.call({'action': 'pull'}),
        throwsA(isA<SyncAccessRequired>()),
      );
      expect(f.pulls, isEmpty);
    },
  );
  test('success and deletion responses must name that same owner', () async {
    final f = RecoveryAuthFixture();
    await f.initialize();
    addTearDown(f.close);
    final transport = SupabaseCanonicalTransport(
      f.main,
      ownerId: recoveryOwner,
    );
    expect(
      (await transport.call({'action': 'pull'}))['ownerId'],
      recoveryOwner,
    );
    f.responseOwner = recoveryOther;
    await expectLater(transport.call({'action': 'pull'}), throwsStateError);
    f.deleted = true;
    await expectLater(transport.call({'action': 'pull'}), throwsStateError);
  });
  test('switching accounts in flight keeps the captured token and rejects the late response', () async {
    final f = RecoveryAuthFixture();
    await f.initialize();
    addTearDown(f.close);
    final transport = SupabaseCanonicalTransport(
      f.main,
      ownerId: recoveryOwner,
    );
    final old = f.main.auth.currentSession!.accessToken;
    f.pullWait = Completer<void>();
    final request = transport.call({'action': 'pull'});
    final rejected = expectLater(request, throwsA(isA<SyncAccessRequired>()));
    for (var i = 0; f.pulls.isEmpty && i < 50; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(f.pulls, hasLength(1));
    expect(f.lastAuthorization, 'Bearer $old');
    await f.switchMainOwner(recoveryOther);
    f.pullWait!.complete();
    await rejected;
    await expectLater(
      transport.call({'action': 'pull'}),
      throwsA(isA<SyncAccessRequired>()),
    );
    expect(f.pulls, hasLength(1));
  });
  test('foreign canonical pulls and receipts preserve local intent without accepting it', () async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
      ownerIdentity: recoveryOwner,
      vaultIdentity: 'user-$recoveryOwner-v1',
    );
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    await c.addAccount(
      'Private bank',
      AccountKind.bank,
      BigInt.from(100000),
      '2026-12-03',
    );
    final transport = ForeignResponse();
    c.connectSync(transport, automatic: false);
    await c.sync!.run();
    expect(transport.server.cursor, 0);
    expect(c.sync!.error, isNotNull);
    transport.foreignPull = false;
    await c.sync!.run();
    expect(transport.server.cursor, 1);
    final rows = await c.database.select(c.database.outboxTable).get();
    expect(rows.single.status, 'pending');
    expect(c.state.accounts.values.single.balanceMinor, BigInt.from(100000));
    expect(c.accountDeleted, isFalse);
  });
}
