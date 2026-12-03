import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/sync/canonical_sync.dart';
import 'package:hisaab/sync/versioned_transport.dart';
import 'package:hisaab/ui/sync_page.dart';

import 'support/fake_canonical_server.dart';

const owner = '11111111-1111-4111-8111-111111111111';
const photo =
    'data:image;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jCioAAAAASUVORK5CYII=';
const kinds = [
  'accounts',
  'people',
  'categories',
  'obligations',
  'budgets',
  'entries',
];
String digest(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

class WireServer implements CanonicalTransport {
  final finance = FakeCanonicalServer();
  final history = <String, Map<String, dynamic>>{};
  final requests = <Map<String, dynamic>>[];
  String responseOwner = owner;
  int assetReads = 0;
  bool missingOnce = false,
      corruptAsset = false,
      brokenChain = false,
      deleteOnPhoto = false;
  bool historyReview = false;
  bool legacyMode = false, reviewNext = false;
  final assets = <String, String>{};
  Map<String, dynamic> wire() {
    final state = LedgerCodec.encode(finance.state);
    final copy = jsonDecode(jsonEncode(state)) as Map<String, dynamic>;
    void ref(Map row) {
      final image = row['photo'];
      if (image is String && image.isNotEmpty) {
        final key = 'hisaab-photo-v1:${sha256.convert(utf8.encode(image))}';
        assets[key] = image;
        row['photo'] = key;
      }
    }

    ref(copy['profile'] as Map);
    for (final person in copy['people'] as List) {
      ref(person as Map);
    }
    return copy;
  }

  Future<void> seed() async {
    await call({
      'action': 'submit',
      'op': 'opening',
      'kind': 'create_account',
      'epoch': 1,
      'payload': {
        'id': 'bank',
        'name': 'Bank',
        'kind': 'bank',
        'amountMinor': '9007199254740993',
        'date': '2026-12-01',
        '_currency': 'PKR',
        '_expected': {},
      },
    });
    await call({
      'action': 'submit',
      'op': 'person',
      'kind': 'upsert_person',
      'epoch': 1,
      'payload': {
        'id': 'friend',
        'name': 'Friend',
        'relationship': 'Friend',
        'avatarColorHex': '#A798FF',
        'avatarSeed': 0,
        'photo': photo,
        '_expected': {},
      },
    });
    await call({
      'action': 'submit',
      'op': 'profile',
      'kind': 'upsert_profile',
      'epoch': 1,
      'payload': {
        'name': 'Owner',
        'color': '#A798FF',
        'photo': photo,
        '_expected': {'profile': 0},
      },
    });
    requests.clear();
  }

  Map<String, dynamic> patch(
    Map<String, dynamic> before,
    Map<String, dynamic> after,
    String from,
    String to,
  ) {
    final sets = <String, dynamic>{}, drops = <String, dynamic>{};
    for (final kind in kinds) {
      final old = {for (final row in before[kind] as List) row['id']: row};
      final now = {for (final row in after[kind] as List) row['id']: row};
      final changed = [
        for (final row in after[kind] as List)
          if (jsonEncode(old[row['id']]) != jsonEncode(row)) row,
      ];
      final removed = old.keys.where((id) => !now.containsKey(id)).toList();
      if (changed.isNotEmpty) sets[kind] = changed;
      if (removed.isNotEmpty) drops[kind] = removed;
    }
    return {
      'from': from,
      'to': to,
      'fromTag': digest(before),
      'tag': digest(after),
      'meta': {
        for (final e in after.entries)
          if (!kinds.contains(e.key)) e.key: e.value,
      },
      'sets': sets,
      'drops': drops,
      'orders': {},
    };
  }

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async {
    requests.add(jsonDecode(jsonEncode(request)) as Map<String, dynamic>);
    if (request['action'] == 'submit') {
      if (reviewNext) {
        reviewNext = false;
        return {
          'status': 'review',
          'reason': 'storage_limit',
          'ownerId': responseOwner,
        };
      }
      final before = wire(), from = '${finance.cursor}';
      try {
        return {...await finance.call(request), 'ownerId': responseOwner};
      } finally {
        if ('${finance.cursor}' != from) {
          final after = wire();
          history[from] = patch(before, after, from, '${finance.cursor}');
        }
      }
    }
    if (request['action'] == 'photos') {
      assetReads++;
      if (deleteOnPhoto) {
        return {
          'status': 'deleted',
          'ownerId': responseOwner,
          'purgeDue': '2027-01-01T00:00:00Z',
        };
      }
      if (missingOnce) {
        missingOnce = false;
        return {'status': 'asset_missing', 'ownerId': responseOwner};
      }
      return {
        'status': 'assets',
        'ownerId': responseOwner,
        'assets': {
          for (final key in request['versions'] as List)
            key: corruptAsset ? 'changed' : assets[key],
        },
      };
    }
    final state = wire(), tag = digest(wire());
    if (legacyMode) {
      final unchanged =
          request['after'] == '${finance.cursor}' &&
          request['epoch'] == finance.epoch;
      return {
        'status': 'active',
        'ownerId': responseOwner,
        'cursor': '${finance.cursor}',
        'epoch': finance.epoch,
        'unchanged': unchanged,
        'state': unchanged ? null : LedgerCodec.encode(finance.state),
      };
    }
    final common = {
      'status': 'active',
      'ownerId': responseOwner,
      'wireVersion': 2,
      'cursor': '${finance.cursor}',
      'epoch': finance.epoch,
      'tag': tag,
    };
    if (historyReview) return {...common, 'status': 'history_review'};
    if (request['after'] == '${finance.cursor}' && request['tag'] == tag) {
      return {...common, 'unchanged': true};
    }
    final patches = <Map<String, dynamic>>[];
    var at = request['after'] as String?, head = request['tag'];
    while (at != null && history.containsKey(at)) {
      final row = history[at]!;
      if (row['fromTag'] != head) break;
      patches.add(row);
      at = row['to'] as String;
      head = row['tag'];
    }
    if (patches.isNotEmpty && at == '${finance.cursor}') {
      if (brokenChain) {
        patches[0] = {...patches[0], 'fromTag': List.filled(64, 'f').join()};
      }
      return {
        ...common,
        'mode': 'delta',
        'base': request['after'],
        'baseTag': request['tag'],
        'patches': patches,
      };
    }
    return {...common, 'mode': 'full', 'state': state};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  Future<
    ({
      FinanceController c,
      WireServer server,
      VersionedCanonicalTransport transport,
    })
  >
  fixture() async {
    final c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
      ownerIdentity: owner,
      vaultIdentity: 'user-$owner-v1',
    );
    addTearDown(() async {
      await c.close();
      c.dispose();
    });
    final server = WireServer();
    await server.seed();
    final transport = VersionedCanonicalTransport(
      db: c.database,
      inner: server,
      ownerId: owner,
    );
    c.connectSync(transport, automatic: false);
    return (c: c, server: server, transport: transport);
  }

  testWidgets(
    'a durable local entry cannot be called up to date before its acknowledgement',
    (tester) async {
      final f = await tester.runAsync(fixture);
      await tester.runAsync(() => f!.c.sync!.run());
      f!.c.sync!.pause();
      await tester.runAsync(
        () => f.c.record(
          kind: MovementKind.income,
          accountId: 'bank',
          amount: BigInt.one,
          date: '2026-12-02',
        ),
      );
      expect(f.c.sync!.lastSuccess, isNotNull);
      expect(f.c.sync!.pendingCount, 1);
      await tester.pumpWidget(MaterialApp(home: SyncPage(controller: f.c)));
      await tester.pumpAndSettle();
      expect(find.text('Waiting to sync'), findsOneWidget);
      expect(find.text('Up to date'), findsNothing);
      expect(find.text('All clear'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test('deduplicated private photos survive restart, unchanged polls and full reconciliation', () async {
    final f = await fixture();
    await f.c.sync!.run();
    expect(f.c.sync!.error, isNull);
    expect(f.server.assetReads, 1);
    expect(f.c.profilePhoto, photo);
    expect(f.c.state.people.values.single.photoPath, photo);
    final saved = await f.c.database.preference(
      VersionedCanonicalTransport.cacheKey,
    );
    expect(saved, isNotNull);
    final data = jsonDecode(saved!) as Map;
    expect(
      (data['state'] as Map)['profile']['photo'],
      startsWith('hisaab-photo-v1:'),
    );
    expect((data['assets'] as Map).length, 1);
    expect(
      (await f.c.portableBackup.snapshot()).contains('canonicalWireCacheV2'),
      isFalse,
    );
    await f.c.sync!.run();
    expect(f.server.assetReads, 1);
    expect(f.server.requests.last['tag'], isNotNull);
    final restarted = VersionedCanonicalTransport(
      db: f.c.database,
      inner: f.server,
      ownerId: owner,
    );
    final full = await restarted.call({'action': 'pull', 'after': null});
    expect(full['state']['profile']['photo'], photo);
    expect(f.server.assetReads, 1);
  });
  test('delta replay keeps exact money and a lost receipt never posts pending intent twice', () async {
    final f = await fixture();
    await f.c.sync!.run();
    await f.c.record(
      kind: MovementKind.income,
      accountId: 'bank',
      amount: BigInt.one,
      date: '2026-12-02',
    );
    f.server.finance.loseResponse = true;
    await f.c.sync!.run();
    expect(f.c.sync!.error, isNotNull);
    await f.c.record(
      kind: MovementKind.income,
      accountId: 'bank',
      amount: BigInt.from(2),
      date: '2026-12-02',
    );
    await f.c.sync!.run();
    expect(f.c.sync!.error, isNull);
    expect(
      f.c.state.accounts['bank']!.balanceMinor,
      BigInt.parse('9007199254740996'),
    );
    expect(
      f.server.finance.state.accounts['bank']!.balanceMinor,
      BigInt.parse('9007199254740996'),
    );
    expect(
      (await f.c.database.select(f.c.database.outboxTable).get()).every(
        (r) => r.status == 'accepted',
      ),
      isTrue,
    );
    expect(f.server.assetReads, 1);
    final cache = jsonDecode(
      (await f.c.database.preference(VersionedCanonicalTransport.cacheKey))!,
    ) as Map;
    expect(cache['state']['accounts'][0]['balance'], '9007199254740996');
    f.server.legacyMode = true;
    f.server.reviewNext = true;
    await f.c.record(
      kind: MovementKind.income,
      accountId: 'bank',
      amount: BigInt.from(3),
      date: '2026-12-02',
    );
    await f.c.sync!.run();
    expect(f.c.sync!.error, isNull);
    expect(
      f.c.state.accounts['bank']!.balanceMinor,
      BigInt.parse('9007199254740996'),
    );
    expect(f.c.sync!.reviewCount, 1);
    expect(
      f.server.requests.any(
        (r) =>
            r['action'] == 'pull' &&
            r.containsKey('after') &&
            r['after'] == null &&
            !r.containsKey('wireVersion'),
      ),
      isTrue,
    );
  });
  test(
    'corrupt assets or a foreign response cannot install a cache or ledger',
    () async {
      final f = await fixture();
      f.server.corruptAsset = true;
      await f.c.sync!.run();
      expect(f.c.sync!.error, isNotNull);
      expect(f.c.state.hasFinancialRecords, isFalse);
      expect(
        await f.c.database.preference(VersionedCanonicalTransport.cacheKey),
        isNull,
      );
      f.server.corruptAsset = false;
      f.server.responseOwner = '22222222-2222-4222-8222-222222222222';
      await f.c.sync!.run();
      expect(f.c.state.hasFinancialRecords, isFalse);
      expect(f.c.accountDeleted, isFalse);
      final count = f.server.requests.length;
      final wrongVault = VersionedCanonicalTransport(
        db: f.c.database,
        inner: f.server,
        ownerId: f.server.responseOwner,
      );
      await expectLater(wrongVault.call({'action': 'pull'}), throwsStateError);
      expect(f.server.requests.length, count);
      expect(
        await f.c.database.preference(VersionedCanonicalTransport.cacheKey),
        isNull,
      );
    },
  );
  test('a missing version retries one full head and a corrupt saved base is rebuilt', () async {
    final f = await fixture();
    f.server.missingOnce = true;
    await f.c.sync!.run();
    expect(f.c.sync!.error, isNull);
    expect(f.server.assetReads, 2);
    final before = f.server.assetReads;
    await f.c.database.setPreference(
      VersionedCanonicalTransport.cacheKey,
      '{"checksum":"corrupt"}',
    );
    await f.c.sync!.run();
    expect(f.c.sync!.error, isNull);
    expect(f.server.assetReads, before + 1);
    expect(
      f.c.state.accounts['bank']!.balanceMinor,
      BigInt.parse('9007199254740993'),
    );
  });
  test(
    'a broken delta chain keeps the durable base and exact local records',
    () async {
      final f = await fixture();
      await f.c.sync!.run();
      final saved = await f.c.database.preference(
        VersionedCanonicalTransport.cacheKey,
      );
      await f.server.call({
        'action': 'submit',
        'op': 'remote-income',
        'kind': 'income',
        'epoch': 1,
        'payload': {
          'accountId': 'bank',
          'amountMinor': '10',
          'date': '2026-12-02',
          '_currency': 'PKR',
          '_expected': {},
        },
      });
      f.server.brokenChain = true;
      await f.c.sync!.run();
      expect(f.c.sync!.error, isNotNull);
      expect(
        await f.c.database.preference(VersionedCanonicalTransport.cacheKey),
        saved,
      );
      expect(
        f.c.state.accounts['bank']!.balanceMinor,
        BigInt.parse('9007199254740993'),
      );
      f.server.brokenChain = false;
      await f.c.sync!.run();
      expect(f.c.sync!.error, isNull);
      expect(
        f.c.state.accounts['bank']!.balanceMinor,
        BigInt.parse('9007199254741003'),
      );
    },
  );
  test(
    'network read alone and a rolled-back projection never publish a cache',
    () async {
      final f = await fixture();
      final response = await f.transport.call({'action': 'pull'});
      expect(
        await f.c.database.preference(VersionedCanonicalTransport.cacheKey),
        isNull,
      );
      await expectLater(
        f.c.database.transaction(() async {
          await f.transport.acceptProjection(response);
          throw StateError('Synthetic projection failure');
        }),
        throwsStateError,
      );
      expect(
        await f.c.database.preference(VersionedCanonicalTransport.cacheKey),
        isNull,
      );
      expect(f.c.state.hasFinancialRecords, isFalse);
    },
  );
  test(
    'history review stops pending uploads before any money is posted',
    () async {
      final f = await fixture();
      await f.c.sync!.run();
      await f.c.record(
        kind: MovementKind.income,
        accountId: 'bank',
        amount: BigInt.one,
        date: '2026-12-02',
      );
      final before = f.server.finance.cursor;
      f.server.historyReview = true;
      await f.c.sync!.run();
      expect(f.c.sync!.error, isNotNull);
      expect(f.c.sync!.historyNeedsReview, isTrue);
      expect(f.server.finance.cursor, before);
      expect(
        (await f.c.database.select(f.c.database.outboxTable).get())
            .single
            .status,
        'pending',
      );
      f.server.historyReview = false;
      await f.c.sync!.run();
      expect(f.c.sync!.error, isNull);
      expect(
        f.c.state.accounts['bank']!.balanceMinor,
        BigInt.parse('9007199254740994'),
      );
    },
  );
  test('deletion during photo lookup clears the owner copy instead of materializing it', () async {
    final f = await fixture();
    f.server.deleteOnPhoto = true;
    await f.c.sync!.run();
    expect(f.c.accountDeleted, isTrue);
    expect(f.c.state.hasFinancialRecords, isFalse);
    expect(
      await f.c.database.preference(VersionedCanonicalTransport.cacheKey),
      isNull,
    );
  });
}
