import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local_database.dart';
import '../security/device_lock.dart';
import '../security/vault_registry.dart';
import '../security/secure_key_store.dart';
import '../sync/canonical_sync.dart';
import '../sync/versioned_transport.dart';

import '../data/portable_backup.dart';
import '../domain/ledger_engine.dart';
import '../domain/ledger_commands.dart';
import '../domain/models.dart';
import '../notifications/payment_reminders.dart';

enum MovementKind {
  expense,
  income,
  lend,
  borrow,
  receive,
  repay,
  transfer,
  refund,
  recoverable,
}

/// One encrypted financial space, isolated by identity. Cloud sync is gated.
class FinanceController extends ChangeNotifier {
  FinanceController._(
    this.database,
    this.state, {
    required this.isDemo,
    required this.activeVaultId,
    required this.activeOwnerId,
    required this.deviceVaultId,
  });

  final HisaabDatabase database;
  final bool isDemo;
  final String activeVaultId;
  final String activeOwnerId;
  final String deviceVaultId;
  LedgerState state;
  bool saving = false;
  bool hideAmounts = false;
  bool hapticsEnabled = true;
  String themePreference = 'system';
  bool soundsEnabled = true;
  String profileName = '';
  String profileColor = '#A798FF';
  String? profilePhoto;
  int get profileAvatarSeed => state.profile['avatarSeed'] as int? ?? 0;
  bool budgetAlertsEnabled = false;
  String? reminderWarning;
  PaymentReminders? reminders;
  DeviceLock? deviceLock;
  CanonicalSync? sync;
  File? _vaultFile;
  String? _keyName;
  bool _eraseOnClose = false;
  bool accountDeleted = false;
  bool recoverySealed = false;
  String? deviceMigrationOwner;
  bool get hasDeviceFile => _vaultFile != null;
  bool _isClosed = false;
  Future<void>? _closeFuture;
  static const vaultId = 'alpha-local-v1';
  static const ownerId = 'local-device-profile';

  static Future<void> _eraseDeletedVault(
    File file,
    String keyName,
    FlutterSecureStorage store,
  ) async {
    await store.delete(key: keyName);
    if (await store.read(key: keyName) != null) {
      throw StateError('Deleted account cleanup needs retry.');
    }
    for (final path in [file.path, '${file.path}-wal', '${file.path}-shm']) {
      final remaining = File(path);
      if (await remaining.exists()) await remaining.delete();
    }
  }

  static String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static String today() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  static Future<FinanceController> openDevice({
    String? authenticatedOwnerId,
  }) async {
    if (authenticatedOwnerId != null &&
        (!VaultSlot.validOwner(authenticatedOwnerId) ||
            authenticatedOwnerId == ownerId)) {
      throw ArgumentError('A verified user ID is required.');
    }
    final owner = authenticatedOwnerId ?? ownerId;
    final selection = await VaultRegistry().read(owner);
    return _openDeviceSlot(selection.active);
  }

  /// Existing device-only copy; never create an empty legacy file during sign-in.
  static Future<FinanceController?> openDeviceMigrationSource({
    required String authenticatedOwnerId,
  }) async {
    if (!VaultSlot.validOwner(authenticatedOwnerId) ||
        authenticatedOwnerId == ownerId) {
      throw ArgumentError('A verified account is required.');
    }
    final selected = await VaultRegistry().read(ownerId);
    final folder = await getApplicationSupportDirectory();
    if (!await File(p.join(folder.path, '${selected.active.id}.sqlite'))
        .exists()) {
      return null;
    }
    return _openDeviceSlot(
      selected.active,
      services: false,
      migrationOwner: authenticatedOwnerId,
    );
  }

  /// Staging never schedules reminders, sync or changes the selected vault.
  static Future<FinanceController> openRecoveryCandidate(VaultSlot slot) async {
    if (slot.id == VaultSlot.original(slot.owner).id) {
      throw StateError('Recovery needs a separate protected vault.');
    }
    final selection = await VaultRegistry().read(slot.owner);
    if (!selection.staged.any((s) => s.id == slot.id)) {
      throw StateError('Register the recovery candidate before opening it.');
    }
    return _openDeviceSlot(slot, staging: true);
  }

  static Future<FinanceController> openSealedCopy(VaultSlot slot) async {
    final selection = await VaultRegistry().read(slot.owner);
    if (!selection.sealed.any((s) => s.id == slot.id)) {
      throw StateError('This locked copy is unavailable. Records are kept.');
    }
    final copy = await _openDeviceSlot(slot, services: false);
    if (copy.deviceLock?.enabled != true) {
      await copy.close();
      copy.dispose();
      throw StateError(
        'The original lock is unavailable. Use a valid backup and key.',
      );
    }
    copy.recoverySealed = true; // Backup/export only; never resume old uploads.
    return copy;
  }

  static Future<void> _eraseOwnerVaults(
    String owner,
    Directory folder,
    FlutterSecureStorage store,
  ) async {
    final selection = await VaultRegistry().read(owner);
    final slots = {
      for (final s in [VaultSlot.original(owner), ...selection.all]) s.id: s,
    };
    for (final slot in slots.values) {
      await _eraseDeletedVault(
        File(p.join(folder.path, '${slot.id}.sqlite')),
        slot.keyName,
        store,
      );
    }
    // The original device-only copy becomes an associated user-held copy after
    // explicit migration. Erase only claims verified inside that encrypted DB.
    if (owner != ownerId) {
      final local = await VaultRegistry().read(ownerId);
      for (final slot in {
        for (final s in [VaultSlot.original(ownerId), ...local.all]) s.id: s,
      }.values) {
        final file = File(p.join(folder.path, '${slot.id}.sqlite'));
        final marker = 'hisaab.erase-device.${slot.id}';
        var pending = await store.read(key: marker);
        if (pending != null && pending != owner) continue;
        if (pending == null) {
          final key = await store.read(key: slot.keyName);
          if (key == null || !await file.exists()) continue;
          final original = HisaabDatabase(
            HisaabDatabase.openEncrypted(file, hexKey64: key),
          );
          bool matches = false;
          try {
            final claim = await original.preference('deviceMigrationClaim');
            final meta = await original
                .select(original.vaultMetaTable)
                .getSingle();
            matches =
                meta.ownerId == ownerId &&
                claim != null &&
                (jsonDecode(claim) as Map)['owner'] == owner;
          } finally {
            await original.close();
          }
          if (!matches) continue;
          await store.write(key: marker, value: owner);
          if (await store.read(key: marker) != owner) {
            throw StateError('Migrated-copy cleanup needs retry.');
          }
          pending = owner;
        }
        if (pending == owner) {
          await _eraseDeletedVault(file, slot.keyName, store);
          await const FlutterSecureKeyStore().delete(
            'hisaab_app_lock_${slot.id}',
            'policy',
          );
          await store.delete(key: marker);
          if (await store.read(key: marker) != null) {
            throw StateError('Migrated-copy cleanup needs retry.');
          }
        }
      }
    }
  }

  static Future<FinanceController> _openDeviceSlot(
    VaultSlot slot, {
    bool staging = false,
    bool services = true,
    String? migrationOwner,
  }) async {
    final authenticatedOwnerId = slot.owner == ownerId ? null : slot.owner;
    final localVault = VaultSlot.original(slot.owner).id;
    final keyName = slot.keyName;
    final folder = await getApplicationSupportDirectory();
    final file = File(p.join(folder.path, '${slot.id}.sqlite'));
    const store = FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
    );
    if (slot.owner == ownerId) {
      final marker = 'hisaab.erase-device.${slot.id}';
      final pending = await store.read(key: marker);
      if (pending != null) {
        if (!VaultSlot.validOwner(pending) || pending == ownerId) {
          throw StateError('Device-copy cleanup ownership is unavailable.');
        }
        await _eraseDeletedVault(file, slot.keyName, store);
        await const FlutterSecureKeyStore().delete(
          'hisaab_app_lock_${slot.id}',
          'policy',
        );
        await store.delete(key: marker);
        if (await store.read(key: marker) != null) {
          throw StateError('Device-copy cleanup needs retry.');
        }
      }
    }
    if (authenticatedOwnerId != null &&
        await store.read(key: 'hisaab.revoked.$authenticatedOwnerId') ==
            'true') {
      await _eraseOwnerVaults(slot.owner, folder, store);
      throw DeletedVaultException();
    }
    if (!staging &&
        (slot.id != localVault || !services) &&
        !await file.exists()) {
      throw StateError(
        'This saved copy is unavailable. Your other records are kept.',
      );
    }
    if (staging && await file.exists()) {
      throw StateError(
        'A recovery candidate already exists. Records are kept.',
      );
    }
    var key = await store.read(key: keyName);
    if (staging && key != null) {
      throw StateError('A recovery key already exists. Start a new recovery.');
    }
    if (key == null) {
      if (await file.exists() ||
          await File('${file.path}-wal').exists() ||
          await File('${file.path}-shm').exists()) {
        throw StateError(
          'The saved vault key is unavailable. Your data has '
          'been kept. Restore device access before trying again.',
        );
      }
      key = '${newId()}${newId()}';
      await store.write(key: keyName, value: key);
      if (await store.read(key: keyName) != key) {
        throw StateError('Protected key storage could not be verified.');
      }
    }
    final db = HisaabDatabase(
      HisaabDatabase.openEncrypted(file, hexKey64: key),
    );
    try {
      final controller = await attach(
        db,
        vaultIdentity: localVault,
        ownerIdentity: authenticatedOwnerId ?? ownerId,
        deviceVaultIdentity: slot.id,
      );
      controller._vaultFile = file;
      controller._keyName = keyName;
      controller.deviceLock = DeviceLock(identity: slot.id);
      await controller.deviceLock!.load();
      if (controller.deviceMigrationOwner != null &&
          controller.deviceMigrationOwner != migrationOwner) {
        throw StateError(
          'This device copy belongs to its signed-in account. Sign in to open it.',
        );
      }
      if (!staging &&
          slot.id != localVault &&
          !controller.deviceLock!.enabled) {
        throw StateError(
          'The recovery lock is unavailable. Your records are kept.',
        );
      }
      if (staging || !services || controller.recoverySealed) return controller;
      await controller.activateDeviceServices();
      return controller;
    } catch (e) {
      await db.close();
      if (e is DeletedVaultException && authenticatedOwnerId != null) {
        // Recover an interruption between the SQL tombstone and secure marker.
        await store.write(
          key: 'hisaab.revoked.$authenticatedOwnerId',
          value: 'true',
        );
        await _eraseOwnerVaults(slot.owner, folder, store);
      }
      rethrow;
    }
  }

  static Future<FinanceController> attach(
    HisaabDatabase db, {
    bool isDemo = false,
    String vaultIdentity = vaultId,
    String ownerIdentity = ownerId,
    String? deviceVaultIdentity,
    ReminderDelivery? reminderDelivery,
  }) async {
    await db.initializeVaultIfNeeded(
      vaultId: vaultIdentity,
      ownerId: ownerIdentity,
      currencyCode: 'PKR',
    );
    final result = FinanceController._(
      db,
      await db.loadLedgerState(vaultId: vaultIdentity),
      isDemo: isDemo,
      activeVaultId: vaultIdentity,
      activeOwnerId: ownerIdentity,
      deviceVaultId: deviceVaultIdentity ?? vaultIdentity,
    );
    final meta = await db.select(db.vaultMetaTable).getSingle();
    result.profileName = await db.preference('profileName') ?? '';
    result.profileColor = await db.preference('profileColor') ?? '#A798FF';
    final savedPhoto = await db.preference('profilePhoto');
    result.profilePhoto = savedPhoto == '' ? null : savedPhoto;
    result.budgetAlertsEnabled = await db.preference('budgetAlerts') == 'true';
    result.hideAmounts = meta.hideAmounts;
    result.hapticsEnabled = meta.hapticsEnabled;
    result.soundsEnabled = meta.soundsEnabled;
    final migration = await db.preference('deviceMigrationClaim');
    if (migration != null) {
      final claim = jsonDecode(migration) as Map<String, dynamic>;
      if (ownerIdentity != ownerId ||
          !VaultSlot.validOwner(claim['owner'] as String) ||
          claim['owner'] == ownerId ||
          !RegExp(r'^device-migration-[a-f0-9]{64}$')
              .hasMatch(claim['batch'] as String)) {
        throw StateError(
          'Device migration ownership is unavailable. Records are kept.',
        );
      }
      result.deviceMigrationOwner = claim['owner'] as String;
      result.recoverySealed = true;
    }
    if (reminderDelivery != null) {
      result.reminders = PaymentReminders(
        db: db,
        vaultId: vaultIdentity,
        delivery: reminderDelivery,
      );
    }
    result.themePreference =
        const {'system', 'light', 'dark'}.contains(meta.themePreference)
        ? meta.themePreference
        : 'system';
    return result;
  }

  static Future<FinanceController> demo() async {
    final controller = await attach(
      HisaabDatabase(NativeDatabase.memory()),
      isDemo: true,
    );
    final date = today();
    await controller.addAccount(
      'Everyday account',
      AccountKind.bank,
      BigInt.from(6850000),
      date,
    );
    await controller.addAccount(
      'Cash wallet',
      AccountKind.cash,
      BigInt.from(450000),
      date,
    );
    await controller.addAccount(
      'Rainy day',
      AccountKind.savings,
      BigInt.from(3000000),
      date,
    );
    await controller.addPerson('Ahsaan', 'Brother', avatarSeed: 0);
    await controller.addPerson('Sara', 'Friend', avatarSeed: 1);
    final bank = controller.state.accounts.values.first.id;
    final people = controller.state.people.values.toList();
    await controller.record(
      kind: MovementKind.lend,
      accountId: bank,
      personId: people[0].id,
      amount: BigInt.from(800000),
      date: date,
      note: 'A little help',
    );
    await controller.record(
      kind: MovementKind.borrow,
      accountId: bank,
      personId: people[1].id,
      amount: BigInt.from(250000),
      date: date,
      note: 'Weekend plans',
    );
    await controller.record(
      kind: MovementKind.expense,
      accountId: bank,
      categoryId: 'cat_food',
      amount: BigInt.from(165000),
      date: date,
      note: 'Groceries',
    );
    return controller;
  }

  Future<void> _apply(
    String kind,
    Map<String, Object?> payload, {
    String? operationId,
    String? currencyCode,
  }) async {
    if (accountDeleted) throw StateError('Account deleted.');
    if (_isClosed || recoverySealed) {
      throw StateError(
        deviceMigrationOwner != null
            ? 'This original device copy is read-only. Open its signed-in account.'
            : 'Recovery is in progress. Records are kept.',
      );
    }
    if (sync?.requiresSignIn == true) {
      throw StateError('Verify your account before recording more changes.');
    }
    if (saving) throw StateError('A save is already in progress.');
    saving = true;
    notifyListeners();
    try {
      final id = operationId ?? newId();
      final prior = await (database.select(
        database.outboxTable,
      )..where((t) => t.opId.equals(id))).getSingleOrNull();
      final original = prior == null
          ? null
          : jsonDecode(prior.payloadJson) as Map<String, dynamic>;
      payload = {
        ...payload,
        '_currency':
            original?['_currency'] ?? currencyCode ?? state.currencyCode,
        '_expected':
            original?['_expected'] ??
            payload['_expected'] ??
            LedgerCommands.expectations(state, kind, payload),
      };
      final result = await database.commitMutation(
        vaultId: activeVaultId,
        opId: id,
        commandKind: kind,
        payload: payload,
        apply: (current) => LedgerCommands.apply(current, id, kind, payload),
      );
      if (accountDeleted) throw StateError('Account deleted.');
      state = result.state;
      sync?.localMutationCommitted(newPending: prior == null);
      try {
        await reminders?.reconcile(state);
        reminderWarning = null;
      } catch (_) {
        reminderWarning =
            'Reminders need attention. Your financial records are saved.';
      }
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  Future<void> setCurrency(String currency) {
    final id = newId();
    return _apply('set_currency', {'currencyCode': currency}, operationId: id);
  }

  Future<void> addAccount(
    String name,
    AccountKind kind,
    BigInt balance,
    String date, {
    String? operationId,
    String? currencyCode,
  }) {
    final id = operationId ?? newId();
    final accountId = 'account_$id';
    return _apply(
      'create_account',
      {
        'id': accountId,
        'name': name,
        'kind': kind.name,
        'amountMinor': balance.toString(),
        'date': date,
      },
      operationId: id,
      currencyCode: currencyCode,
    );
  }

  Future<String> addPerson(
    String name,
    String relationship, {
    String? operationId,
    int? avatarSeed,
    String? avatarColorHex,
    String? photo,
  }) async {
    final id = operationId ?? newId();
    final personId = 'person_$id';
    final seed = id.codeUnits.fold<int>(
      0,
      (value, unit) => (value * 31 + unit) % 1000000,
    );
    const colors = ['#A798FF', '#69D8BD', '#FFB66F', '#EFA5CE', '#8AC7F8'];
    final person = Person(
      id: personId,
      name: name.trim(),
      relationship: relationship.trim(),
      avatarColorHex: avatarColorHex ?? colors[seed % colors.length],
      avatarSeed: avatarSeed ?? seed,
      photoPath: photo,
    );
    await _apply('upsert_person', {
      'id': personId,
      'name': person.name,
      'relationship': person.relationship,
      'avatarColorHex': person.avatarColorHex,
      'avatarSeed': person.avatarSeed,
      'photo': person.photoPath,
    }, operationId: id);
    return personId;
  }

  Future<void> record({
    required MovementKind kind,
    required String accountId,
    required BigInt amount,
    required String date,
    String? personId,
    String? categoryId,
    String? toAccountId,
    String? dueDate,
    BigInt? recoverableAmount,
    String? correctionEntryId,
    String note = '',
    List<PaymentAllocation>? allocations,
    bool confirmExcess = false,
    String? operationId,
    String? currencyCode,
  }) {
    final id = operationId ?? newId();
    return _apply(
      kind.name,
      {
        'accountId': accountId,
        'correctionEntryId': correctionEntryId,
        'amountMinor': amount.toString(),
        'date': date,
        'personId': personId,
        'categoryId': categoryId,
        'toAccountId': toAccountId,
        'dueDate': dueDate,
        'note': note,
        'confirmExcess': confirmExcess,
        'recoverableMinor': recoverableAmount?.toString(),
        'allocations': allocations
            ?.map(
              (a) => {
                'obligationId': a.obligationId,
                'amountMinor': a.amountMinor.toString(),
              },
            )
            .toList(),
      },
      operationId: id,
      currencyCode: currencyCode,
    );
  }

  void connectSync(CanonicalTransport transport, {bool automatic = true}) {
    sync = CanonicalSync(
      db: database,
      vault: activeVaultId,
      ownerId: activeOwnerId,
      transport: transport,
      deleted: _clearDeletedAccount,
      changed: () async {
        state = await database.loadLedgerState(vaultId: activeVaultId);
        profileName = state.profile['name'] as String? ?? '';
        profileColor = state.profile['color'] as String? ?? '#A798FF';
        profilePhoto = state.profile['photo'] as String?;
        notifyListeners();
        await reminders?.reconcile(state);
      },
    );
    unawaited(sync!.refreshCounts().catchError((Object _) {}));
    if (automatic) {
      sync!.start();
    }
  }

  Future<void> activateDeviceServices() async {
    if (isDemo || _vaultFile == null) return;
    final delivery = DeviceReminderDelivery.instance;
    reminders ??= PaymentReminders(
      db: database,
      vaultId: activeVaultId,
      delivery: delivery,
    );
    try {
      await delivery.prepare();
      await reminders!.reconcile(state);
    } catch (_) {
      reminderWarning =
          'Reminders need attention. Your financial records are saved.';
    }
    if (sync == null &&
        activeOwnerId != ownerId &&
        const bool.fromEnvironment('HISAAB_SYNC_READY')) {
      connectSync(
        VersionedCanonicalTransport(
          db: database,
          ownerId: activeOwnerId,
          inner: SupabaseCanonicalTransport(
            Supabase.instance.client,
            ownerId: activeOwnerId,
          ),
        ),
      );
    }
  }

  /// Only an empty recovery candidate receives a canonical accepted projection.
  /// Pending commands are deliberately never read from the sealed source.
  Future<void> restoreAcceptedLedger(
    LedgerState accepted, {
    required BigInt cursor,
    required int epoch,
  }) async {
    PortableBackup.validateLedger(accepted);
    if (isDemo ||
        saving ||
        recoverySealed ||
        accountDeleted ||
        cursor.isNegative ||
        cursor > BigInt.parse('9223372036854775807') ||
        epoch < 1 ||
        epoch > 2147483647) {
      throw StateError('Recovery target is unavailable. Records are kept.');
    }
    await database.transaction(() async {
      final existing = await database.loadLedgerState(vaultId: activeVaultId);
      if (existing.hasFinancialRecords ||
          existing.people.isNotEmpty ||
          (await database.select(database.outboxTable).get()).isNotEmpty) {
        throw StateError('Recovery requires an empty protected vault.');
      }
      await database.replaceProjection(accepted, cursor: cursor, epoch: epoch);
    });
    state = await database.loadLedgerState(vaultId: activeVaultId);
    profileName = state.profile['name'] as String? ?? '';
    profileColor = state.profile['color'] as String? ?? '#A798FF';
    profilePhoto = state.profile['photo'] as String?;
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    final online = sync;
    if (online == null || activeOwnerId == ownerId || saving) {
      throw StateError('Sign in and connect before deleting your account.');
    }
    final result = await online.transport.call({'action': 'delete'});
    if (result['status'] != 'deleting') {
      throw StateError('Deletion was not confirmed. Your records are kept.');
    }
    await online.pauseAndWait();
    online.requiresSignIn = true;
    try {
      await _clearDeletedAccount();
      await online.stop();
    } catch (_) {
      online.resume();
      rethrow;
    }
  }

  Future<void> acceptVerifiedDeletion(Map<String, dynamic> response) async {
    if (response['status'] != 'deleted' ||
        response['ownerId'] != activeOwnerId ||
        response['purgeDue'] is! String ||
        DateTime.tryParse(response['purgeDue'] as String) == null) {
      throw StateError('Deletion status could not be verified.');
    }
    await _clearDeletedAccount();
  }

  /// Hide an associated original immediately; its claim stays intact until the
  /// authenticated owner's cleanup closes and erases the encrypted file.
  void hideDeletedMigrationCopy(String owner) {
    if (deviceMigrationOwner != owner) return;
    accountDeleted = true;
    recoverySealed = true;
    profileName = '';
    profilePhoto = null;
    state = LedgerState.withDefaults();
    deviceLock?.lock();
    notifyListeners();
  }

  Future<void> _clearDeletedAccount() async {
    // Hide private routes immediately, including while native cleanup retries.
    accountDeleted = true;
    profileName = '';
    profilePhoto = null;
    profileColor = '#A798FF';
    state = LedgerState.withDefaults();
    deviceLock?.lock();
    notifyListeners();
    const store = FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
    );
    Object? markerFailure;
    try {
      final marker = 'hisaab.revoked.$activeOwnerId';
      await store.write(key: marker, value: 'true');
      if (await store.read(key: marker) != 'true') {
        throw StateError('Deleted account cleanup needs retry.');
      }
    } catch (e) {
      markerFailure = e;
    }
    Object? cancellationFailure;
    try {
      await pauseReminders();
    } catch (e) {
      cancellationFailure = e;
    }
    await database.transaction(() async {
      for (final table in database.allTables.where(
        (t) => t.actualTableName != 'vault_meta_table',
      )) {
        await database.customStatement(
          'DELETE FROM "${table.actualTableName}"',
        );
      }
      await database.customStatement('DELETE FROM device_preferences');
      await database.customStatement(
        "UPDATE vault_meta_table SET vault_status='deleted'",
      );
    });
    state = LedgerState.withDefaults();
    _eraseOnClose = true;
    budgetAlertsEnabled = false;
    reminderWarning = null;
    notifyListeners();
    if (markerFailure != null) throw markerFailure;
    if (cancellationFailure != null) throw cancellationFailure;
  }

  Future<void> setBudgetAlerts(bool enabled) async {
    if (enabled &&
        (reminders == null || !await reminders!.delivery.requestPermission())) {
      throw StateError(
        'Notifications are off. You can still review budgets in Money.',
      );
    }
    await database.setPreference('budgetAlerts', enabled.toString());
    budgetAlertsEnabled = enabled;
    notifyListeners();
    await reminders?.reconcile(state);
  }

  Future<void> snoozeReminder(String obligationId) async {
    await reminders?.snooze(obligationId, state);
  }

  Future<void> writeOff({
    required String operationId,
    required String obligationId,
    required int expectedRevision,
    required BigInt amount,
    required String date,
    required String reason,
    String? currencyCode,
  }) => _apply(
    'forgive_obligation',
    {
      'obligationId': obligationId,
      'amountMinor': amount.toString(),
      'date': date,
      'reason': reason.trim(),
      '_expected': {'obligation:$obligationId': expectedRevision},
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> changeBillCategory(Obligation bill, String? categoryId) =>
      _apply('edit_bill_category', {
        'billId': bill.id,
        'categoryId': categoryId,
        '_expected': {'obligation:${bill.id}': bill.revision},
      });

  Future<void> setProfile({
    required String name,
    required String color,
    String? photo,
    int avatarSeed = 0,
    int? expectedRevision,
  }) async {
    await _apply('upsert_profile', {
      'name': name.trim(),
      'color': color,
      'photo': photo,
      'avatarSeed': avatarSeed,
      if (expectedRevision != null) '_expected': {'profile': expectedRevision},
    });
    if (accountDeleted) throw StateError('Account deleted.');
    profileName = name.trim();
    profileColor = color;
    profilePhoto = photo;
    notifyListeners();
  }

  Future<void> editAccount(
    String id,
    String name,
    bool archived, {
    int? expectedRevision,
  }) => _apply('edit_account', {
    'id': id,
    'name': name.trim(),
    'archived': archived,
    if (expectedRevision != null)
      '_expected': {'account:$id': expectedRevision},
  });

  Future<void> editPerson(Person person) => _apply('upsert_person', {
    'id': person.id,
    'name': person.name.trim(),
    'relationship': person.relationship.trim(),
    'avatarColorHex': person.avatarColorHex,
    'avatarSeed': person.avatarSeed,
    'photo': person.photoPath,
    'archived': person.archived,
    '_expected': {'person:${person.id}': person.revision},
  });

  Future<void> editCategory(SpendingCategory category) =>
      _apply('edit_category', {
        'id': category.id,
        'name': category.name.trim(),
        'archived': category.archived,
        '_expected': {'category:${category.id}': category.revision},
      });

  Future<void> archiveEntry(String entryId, bool archived) => _apply(
    'archive_entry',
    {'entryId': entryId, 'archived': archived, 'date': today()},
  );

  Future<void> recategorize(String entryId, String categoryId) => _apply(
    'recategorize_entry',
    {'entryId': entryId, 'categoryId': categoryId},
  );

  Future<void> reverse(String entryId, String reason) {
    final id = newId();
    return _apply('reverse_entry', {
      'entryId': entryId,
      'reason': reason,
      'date': today(),
    }, operationId: id);
  }

  Future<void> addOpeningDebt({
    required String operationId,
    required String personId,
    required ObligationDirection direction,
    required BigInt amount,
    required String date,
    String? dueDate,
    String note = '',
    String? currencyCode,
  }) => _apply(
    'opening_obligation',
    {
      'personId': personId,
      'direction': direction.name,
      'amountMinor': amount.toString(),
      'date': date,
      'dueDate': dueDate,
      'note': note,
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> addBill({
    required String operationId,
    required String title,
    required BigInt amount,
    required String date,
    String? dueDate,
    String? categoryId,
    String? currencyCode,
  }) => _apply(
    'create_bill',
    {
      'title': title,
      'amountMinor': amount.toString(),
      'date': date,
      'dueDate': dueDate,
      'categoryId': categoryId,
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> payBill({
    required String operationId,
    required String billId,
    required String accountId,
    required BigInt amount,
    required String date,
    String? correctionEntryId,
    String? currencyCode,
  }) => _apply(
    'pay_bill',
    {
      'billId': billId,
      'correctionEntryId': correctionEntryId,
      'accountId': accountId,
      'amountMinor': amount.toString(),
      'date': date,
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> togglePrivacy() async {
    final next = !hideAmounts;
    await database.customStatement(
      'UPDATE vault_meta_table SET hide_amounts = ?',
      [next ? 1 : 0],
    );
    hideAmounts = next;
    notifyListeners();
  }

  String budgetVersion(String categoryId) =>
      LedgerCommands.expectations(state, 'set_budget', {
            'categoryId': categoryId,
          })['budget:$categoryId']
          as String? ??
      '';

  Future<void> setBudget({
    required String operationId,
    required String categoryId,
    required String month,
    required BigInt limit,
    required bool futureMonths,
    String? expectedVersion,
    String? currencyCode,
  }) => _apply(
    'set_budget',
    {
      'categoryId': categoryId,
      'month': month,
      'limitMinor': limit.toString(),
      'futureMonths': futureMonths,
      if (expectedVersion != null)
        '_expected': {
          if (expectedVersion.isNotEmpty) 'budget:$categoryId': expectedVersion,
        },
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> addCategory({
    required String operationId,
    required String name,
  }) => _apply('create_category', {
    'name': name.trim(),
  }, operationId: operationId);

  Future<void> updateInvestment({
    required String operationId,
    required String accountId,
    required BigInt value,
    required String date,
    String note = '',
    int? expectedRevision,
    String? currencyCode,
  }) => _apply(
    'investment_valuation',
    {
      'accountId': accountId,
      'valueMinor': value.toString(),
      'date': date,
      'note': note,
      if (expectedRevision != null)
        '_expected': {'account:$accountId': expectedRevision},
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> correctBalance({
    required String operationId,
    required String accountId,
    required BigInt value,
    required String date,
    required String explanation,
    int? expectedRevision,
    String? currencyCode,
  }) => _apply(
    'balance_correction',
    {
      'accountId': accountId,
      'valueMinor': value.toString(),
      'date': date,
      'explanation': explanation,
      if (expectedRevision != null)
        '_expected': {'account:$accountId': expectedRevision},
    },
    operationId: operationId,
    currencyCode: currencyCode,
  );

  Future<void> setHaptics(bool enabled) async {
    await database.customStatement(
      'UPDATE vault_meta_table SET haptics_enabled = ?',
      [enabled ? 1 : 0],
    );
    hapticsEnabled = enabled;
    notifyListeners();
  }

  Future<void> setTheme(String preference) async {
    if (!const {'system', 'light', 'dark'}.contains(preference)) {
      throw ArgumentError.value(preference, 'preference', 'Unknown appearance');
    }
    await database.customStatement(
      'UPDATE vault_meta_table SET theme_preference = ? WHERE vault_id = ?',
      [preference, activeVaultId],
    );
    themePreference = preference;
    notifyListeners();
  }

  Future<void> setReminder(
    String obligationId,
    DateTime at, {
    bool details = false,
  }) async {
    if (isDemo || reminders == null) {
      throw StateError('Reminders are available in the device app.');
    }
    try {
      await reminders!.set(
        obligationId: obligationId,
        at: at,
        details: details,
        state: state,
      );
      reminderWarning = null;
    } catch (_) {
      reminderWarning = 'Reminder could not be scheduled. Your payment records are unchanged.';
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> disableReminder(String obligationId) async {
    await reminders?.disable(obligationId);
    reminderWarning = null;
    notifyListeners();
  }

  Future<void> setNotificationSound(bool enabled) async {
    await database.customStatement(
      'UPDATE vault_meta_table SET sounds_enabled = ? WHERE vault_id = ?',
      [enabled ? 1 : 0, activeVaultId],
    );
    soundsEnabled = enabled;
    try {
      await reminders?.reconcile(state);
      reminderWarning = null;
    } catch (_) {
      reminderWarning =
          'Saved your preference. Reminder delivery needs attention.';
    }
    notifyListeners();
  }

  Future<void> pauseReminders() async {
    await reminders?.close();
  }

  Future<void> reloadAfterMigration() async {
    state = await database.loadLedgerState(vaultId: activeVaultId);
    profileName = state.profile['name'] as String? ?? '';
    profileColor = state.profile['color'] as String? ?? '#A798FF';
    profilePhoto = state.profile['photo'] as String?;
    final meta = await database.select(database.vaultMetaTable).getSingle();
    hideAmounts = meta.hideAmounts;
    themePreference = meta.themePreference;
    soundsEnabled = meta.soundsEnabled;
    hapticsEnabled = meta.hapticsEnabled;
    notifyListeners();
  }

  Future<void> sealForRecovery() async {
    if (_isClosed || isDemo || saving || accountDeleted) {
      throw StateError('Finish the current save before recovery.');
    }
    recoverySealed = true;
    deviceLock?.lock();
    notifyListeners();
    await sync?.pauseAndWait();
    await pauseReminders();
  }

  Future<void> resumeAfterRecovery() async {
    if (accountDeleted || _isClosed) return;
    if (deviceMigrationOwner != null) return;
    recoverySealed = false;
    sync?.resume();
    try {
      await reminders?.reconcile(state);
    } catch (_) {
      reminderWarning = 'Reminders need attention. Your records are saved.';
    }
    notifyListeners();
  }

  PortableBackup get portableBackup =>
      PortableBackup(database, vaultId: activeVaultId, ownerId: activeOwnerId);

  Future<void> restoreBackup(BackupPreview preview) async {
    if (accountDeleted) throw StateError('Account deleted.');
    if (isDemo || saving || recoverySealed) {
      throw StateError('Finish the current save or recovery first.');
    }
    saving = true;
    notifyListeners();
    try {
      final restored = await database.transaction(() async {
        final ledger = await portableBackup.restore(preview);
        final meta = await database.select(database.vaultMetaTable).getSingle();
        return (ledger, meta);
      });
      if (accountDeleted) throw StateError('Account deleted.');
      state = restored.$1;
      profileName = state.profile['name'] as String? ?? '';
      profileColor = state.profile['color'] as String? ?? '#A798FF';
      profilePhoto = state.profile['photo'] as String?;
      hideAmounts = restored.$2.hideAmounts;
      hapticsEnabled = restored.$2.hapticsEnabled;
      soundsEnabled = restored.$2.soundsEnabled;
      themePreference =
          const {
            'system',
            'light',
            'dark',
          }.contains(restored.$2.themePreference)
          ? restored.$2.themePreference
          : 'system';
      reminderWarning = null;
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  Future<void> close() => _closeFuture ??= _close();

  Future<void> _close() async {
    _isClosed = true;
    await sync?.stop();
    await reminders?.drain();
    await database.close();
    if (_eraseOnClose && _keyName != null) {
      const store = FlutterSecureStorage(
        aOptions: AndroidOptions(resetOnError: false),
      );
      final file = _vaultFile;
      if (file != null) {
        await _eraseOwnerVaults(activeOwnerId, file.parent, store);
      }
    }
  }
}
