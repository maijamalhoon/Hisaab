import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/application/vault_recovery.dart';
import 'package:hisaab/auth/recovery_identity.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/security/device_lock.dart';
import 'package:hisaab/security/secure_key_store.dart';
import 'package:hisaab/security/vault_registry.dart';

const recoveryOwner = '11111111-1111-4111-8111-111111111111';
const recoveryOther = '22222222-2222-4222-8222-222222222222';

class RecoveryAuthFixture {
  String returnedOwner = recoveryOwner;
  String checkedOwner = recoveryOwner;
  String responseOwner = recoveryOwner;
  bool deleted = false;
  String cursor = '9007199254740993';
  int epoch = 7, sends = 0, exchanges = 0, refreshes = 0;
  Map<String, dynamic> wire = LedgerCodec.encode(LedgerState.withDefaults());
  late final main = SupabaseClient(
    'https://example.supabase.co',
    'sb_publishable_synthetic',
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: RecoveryPkceStorage(),
    ),
    httpClient: MockClient(_handle),
  );
  late final verification = SupabaseClient(
    'https://example.supabase.co',
    'sb_publishable_synthetic',
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: RecoveryPkceStorage(),
    ),
    httpClient: MockClient(_handle),
  );
  late RecoveryIdentity identity;
  final pulls = <Map<String, dynamic>>[];
  Completer<void>? pullWait;
  String? lastAuthorization;
  int functionStatus = 200;
  String functionCode = 'sync_not_ready';
  Future<void> switchMainOwner(String id) =>
      main.auth.setInitialSession(jsonEncode(_session(id, 'switch')));

  Map<String, dynamic> _user(String id) => {
    'id': id,
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': 'owner@example.test',
    'email_confirmed_at': '2026-12-03T00:00:00Z',
    'created_at': '2026-12-03T00:00:00Z',
    'app_metadata': {},
    'user_metadata': {},
  };
  Map<String, dynamic> _session(String id, String suffix) {
    String enc(Object value) =>
        base64UrlEncode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return {
      'access_token':
          '${enc({'alg': 'HS256'})}.${enc({'sub': id, 'exp': expiry})}.synthetic-$suffix',
      'refresh_token': 'synthetic-refresh-$suffix',
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': expiry,
      'user': _user(id),
    };
  }

  Future<http.Response> _handle(http.Request request) async {
    Object data;
    if (request.url.path.endsWith('/otp')) {
      sends++;
      final body = jsonDecode(request.body) as Map;
      if (body['create_user'] != false) {
        throw StateError('Recovery cannot create a user.');
      }
      data = {};
    } else if (request.url.path.endsWith('/verify')) {
      exchanges++;
      data = _session(returnedOwner, 'fresh');
    } else if (request.url.path.endsWith('/user')) {
      data = _user(checkedOwner);
    } else if (request.url.path.endsWith('/token')) {
      refreshes++;
      data = _session(recoveryOwner, 'adopted');
    } else if (request.url.path.endsWith('/logout')) {
      return http.Response('', 204);
    } else if (request.url.path.endsWith('/finance-sync')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['action'] != 'pull') {
        throw StateError('Recovery must never submit money.');
      }
      pulls.add(body);
      lastAuthorization = request.headers['Authorization'];
      await pullWait?.future;
      if (functionStatus != 200) {
        return http.Response(
          jsonEncode({
            'code': functionCode,
            'error': 'Account sync is not enabled.',
          }),
          functionStatus,
          headers: {'content-type': 'application/json'},
        );
      }
      if (deleted) {
        return http.Response(
          jsonEncode({
            'status': 'deleted',
            'ownerId': responseOwner,
            'purgeDue': '2026-12-30T00:00:00Z',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      final unchanged = body['after'] == cursor && body['epoch'] == epoch;
      data = {
        'status': 'active',
        'ownerId': responseOwner,
        'cursor': cursor,
        'epoch': epoch,
        'unchanged': unchanged,
        'state': unchanged ? null : wire,
      };
    } else {
      throw StateError(
        'Unexpected synthetic auth request: ${request.url.path}',
      );
    }
    return http.Response(
      jsonEncode(data),
      200,
      headers: {'content-type': 'application/json'},
    );
  }

  Future<void> initialize({
    Duration lifetime = const Duration(minutes: 5),
  }) async {
    await main.auth.setInitialSession(
      jsonEncode(_session(recoveryOwner, 'original')),
    );
    identity = RecoveryIdentity(
      owner: recoveryOwner,
      originalVault: VaultSlot.original(recoveryOwner).id,
      mainClient: main,
      verificationClient: verification,
      permitLifetime: lifetime,
    );
  }

  Future<RecoveryPermit> verify() async {
    await identity.sendCode('owner@example.test');
    await identity.verifyCode('owner@example.test', '12345678');
    return identity.permit!;
  }

  Future<void> close() async {
    await identity.close();
    await main.dispose();
  }
}

class RecoveryVaultFixture {
  RecoveryVaultFixture({SecureKeyStore? store, this.directory})
    : store = store ?? InMemoryKeyStore();
  final Directory? directory;
  final SecureKeyStore store;
  late final registry = VaultRegistry(store: store);
  late FinanceController original;
  final opened = <FinanceController>[];
  int serial = 0;
  static String policy(String id) => 'hisaab_app_lock_$id';

  Future<void> initialize() async {
    original = await _controller(VaultSlot.original(recoveryOwner));
    await store.write(
      policy(original.deviceVaultId),
      'policy',
      jsonEncode({
        'version': 1,
        'length': 6,
        'salt': base64Encode(List.filled(32, 7)),
        'hash': base64Encode(List.filled(32, 8)),
        'failures': 0,
        'until': 0,
        'biometrics': false,
      }),
    );
    await original.deviceLock!.load();
  }

  Future<FinanceController> _controller(VaultSlot slot) async {
    final folder = directory;
    var database = HisaabDatabase(NativeDatabase.memory());
    if (folder != null) {
      await database.close();
      var key = await store.read('synthetic-db-keys', slot.keyName);
      if (key == null) {
        key = '${FinanceController.newId()}${FinanceController.newId()}';
        await store.write('synthetic-db-keys', slot.keyName, key);
      }
      database = HisaabDatabase(
        HisaabDatabase.openEncrypted(
          File('${folder.path}/${slot.id}.sqlite'),
          hexKey64: key,
          inBackground: false,
        ),
      );
    }
    final c = await FinanceController.attach(
      database,
      ownerIdentity: slot.owner,
      vaultIdentity: VaultSlot.original(slot.owner).id,
      deviceVaultIdentity: slot.id,
    );
    c.deviceLock = DeviceLock(identity: slot.id, store: store);
    await c.deviceLock!.load();
    opened.add(c);
    return c;
  }

  Future<FinanceController> reopenSelected() async =>
      _controller((await registry.read(recoveryOwner)).active);

  Future<FinanceController> reopenOriginal() async =>
      _controller(VaultSlot.original(recoveryOwner));

  VaultRecovery recovery() => VaultRecovery(
    original: original,
    registry: registry,
    openCandidate: _controller,
    nonce: () => (++serial).toRadixString(16).padLeft(32, '0'),
  );

  Future<void> close() async {
    for (final c in opened) {
      await c.close();
    }
  }
}
