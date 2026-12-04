import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../data/local_database.dart';
import '../data/portable_backup.dart';
import '../domain/ledger_codec.dart';
import '../domain/ledger_commands.dart';
import '../domain/ledger_engine.dart';
import '../domain/models.dart';
import '../sync/canonical_sync.dart';
import 'finance_controller.dart';

Object? _canonical(Object? value) {
  if (value is Map) {
    return {
      for (final key in value.keys.cast<String>().toList()..sort())
        key: _canonical(value[key]),
    };
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}

String _hash(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(_canonical(value)))).toString();
Map<String, dynamic> _comparison(LedgerState state) {
  final wire = LedgerCodec.encode(state)
    ..remove('alerts'); // Device delivery bookkeeping.
  for (final key in [
    'accounts',
    'people',
    'categories',
    'obligations',
    'budgets',
    'entries',
  ]) {
    (wire[key] as List).sort(
      (a, b) => (a['id'] as String).compareTo(b['id'] as String),
    );
  }
  return wire;
}

class DeviceMigrationPreview {
  DeviceMigrationPreview(
    this.sourceFingerprint,
    this.batch,
    this.commands,
    this.state,
    this.epoch,
    this.alreadyOnline,
  );
  final String sourceFingerprint, batch;
  final List<Map<String, dynamic>> commands;
  final LedgerState state;
  final int epoch;
  final bool alreadyOnline;
}

/// An unowned device copy can move into exactly one explicitly chosen account.
/// Source freeze, server batch receipts and local projection are independently
/// durable; retry after any lost acknowledgement preserves the operation IDs.
class DeviceMigration {
  DeviceMigration({
    required this.source,
    required this.target,
    required this.transport,
    required this.isCurrentOwner,
  });
  final FinanceController source, target;
  final CanonicalTransport transport;
  final bool Function(String owner) isCurrentOwner;
  bool _closed = false, _busy = false;
  DeviceMigrationPreview? _prepared;
  String? _preparedCommandsHash;
  void cancel() => _closed = true;
  Future<void> _checkDeletion(Map<String, dynamic> response) async {
    if (response['status'] != 'deleted' ||
        response['ownerId'] != target.activeOwnerId ||
        response['purgeDue'] is! String ||
        DateTime.tryParse(response['purgeDue'] as String) == null) {
      return;
    }
    source.hideDeletedMigrationCopy(target.activeOwnerId);
    await target.acceptVerifiedDeletion(response);
    throw StateError('This account was deleted. Sign out to finish cleanup.');
  }

  void _guard() {
    if (_closed ||
        source.isDemo ||
        target.isDemo ||
        source.accountDeleted ||
        target.accountDeleted ||
        source.activeOwnerId != FinanceController.ownerId ||
        target.activeOwnerId == FinanceController.ownerId ||
        !isCurrentOwner(target.activeOwnerId) ||
        source.deviceLock?.locked == true ||
        target.deviceLock?.locked == true) {
      throw StateError(
        'Unlock both copies and verify the selected account. Your records are kept.',
      );
    }
  }

  Future<({LedgerState state, List<OutboxTableData> rows, String fingerprint})>
  _source() => source.database.transaction(() async {
    final state = await source.database.loadLedgerState(
      vaultId: source.activeVaultId,
    );
    final rows =
        await (source.database.select(source.database.outboxTable)..orderBy([
              (t) => OrderingTerm.asc(t.createdAtMs),
              (t) => OrderingTerm.asc(t.rowId),
            ]))
            .get();
    for (final row in rows) {
      if (HisaabDatabase.commandPayloadHash(
            row.commandKind,
            jsonDecode(row.payloadJson) as Map<String, dynamic>,
          ) !=
          row.payloadHash) {
        throw StateError('A device operation changed. The original is kept.');
      }
    }
    PortableBackup.validateLedger(
      state,
      pendingOperationIds: rows.map((r) => r.opId).toSet(),
    );
    final fingerprint = _hash({
      'device': source.deviceVaultId,
      'state': _comparison(state),
      'commands': [
        for (final r in rows)
          {
            'op': r.opId,
            'kind': r.commandKind,
            'hash': r.payloadHash,
            'status': r.status,
          },
      ],
    });
    return (state: state, rows: rows, fingerprint: fingerprint);
  });
  Future<DeviceMigrationPreview> prepare() async {
    _guard();
    await target.sync?.pauseAndWait();
    final original = await _source();
    if (original.rows.isEmpty ||
        original.rows.any((r) => !['pending', 'accepted'].contains(r.status))) {
      throw StateError(
        'This device copy needs review before migration. Keep its backup and original key.',
      );
    }
    final commands = <Map<String, dynamic>>[];
    var replay = LedgerState.withDefaults();
    void add(String op, String kind, Map<String, dynamic> payload) {
      final normalized = _canonical(payload) as Map<String, dynamic>;
      final next = LedgerCommands.apply(replay, op, kind, normalized).state;
      LedgerCodec.validateChangedMoney(next, replay);
      replay = next;
      commands.add({'op': op, 'kind': kind, 'payload': normalized});
    }

    if (original.state.currencyCode != 'PKR' &&
        !original.rows.any((r) => r.commandKind == 'set_currency')) {
      add(
        'migration-currency-${original.fingerprint.substring(0, 32)}',
        'set_currency',
        {'currencyCode': original.state.currencyCode},
      );
    }
    for (final row in original.rows) {
      final payload = jsonDecode(row.payloadJson) as Map<String, dynamic>;
      if (LedgerCommands.requiresCurrency(row.commandKind)) {
        payload.putIfAbsent('_currency', () => original.state.currencyCode);
      }
      if (row.commandKind == 'reverse_entry' && payload['date'] == null) {
        payload['date'] = original.state.entries
            .where(
              (e) => e.opId == row.opId && e.kind == LedgerEntryKind.reversal,
            )
            .firstOrNull
            ?.effectiveDate;
      }
      payload.putIfAbsent(
        '_expected',
        () => LedgerCommands.expectations(replay, row.commandKind, payload),
      );
      add(row.opId, row.commandKind, payload);
    }
    if (_hash(_comparison(replay)) != _hash(_comparison(original.state))) {
      throw StateError(
        'The operation history does not reproduce this device copy exactly. No records were moved.',
      );
    }
    // Older device-only profiles predate profile commands. Preserve the displayed
    // profile with a separate nonfinancial command, after exact financial proof.
    if (source.profileName != (replay.profile['name'] ?? '') ||
        source.profilePhoto != replay.profile['photo'] ||
        source.profileColor != (replay.profile['color'] ?? '#A798FF')) {
      final payload = <String, dynamic>{
        'name': source.profileName,
        'color': source.profileColor,
        'photo': source.profilePhoto,
        'avatarSeed': source.profileAvatarSeed,
      };
      payload['_expected'] = LedgerCommands.expectations(
        replay,
        'upsert_profile',
        payload,
      );
      add(
        'migration-profile-${original.fingerprint.substring(0, 32)}',
        'upsert_profile',
        payload,
      );
    }
    final batch =
        'device-migration-${_hash({'owner': target.activeOwnerId, 'source': original.fingerprint})}';
    if (commands.length > 2048 ||
        utf8
                .encode(
                  jsonEncode({
                    'action': 'migrate',
                    'commands': commands,
                    'batch': batch,
                    'epoch': 1,
                    'preview': true,
                  }),
                )
                .length >
            2000000) {
      throw StateError(
        'This copy exceeds the supported migration size. Keep using the original and retain its backup.',
      );
    }
    final claim = await source.database.preference('deviceMigrationClaim');
    if (claim != null) {
      final saved = jsonDecode(claim) as Map;
      if (saved['owner'] != target.activeOwnerId || saved['batch'] != batch) {
        throw StateError(
          'This device copy is reserved for a different account. Its original is kept.',
        );
      }
    }
    final cloud = await transport.call({'action': 'pull'});
    _guard();
    await _checkDeletion(cloud);
    if (cloud['ownerId'] != target.activeOwnerId ||
        cloud['status'] != 'active' ||
        cloud['epoch'] is! int) {
      throw StateError('Account ownership could not be verified.');
    }
    final result = await transport.call({
      'action': 'migrate',
      'batch': batch,
      'commands': commands,
      'epoch': cloud['epoch'],
      'preview': true,
    });
    _guard();
    await _checkDeletion(result);
    if (result['ownerId'] != target.activeOwnerId ||
        !['ready', 'accepted'].contains(result['status'])) {
      throw StateError(
        'This account already has different records or needs recovery. Your device copy stays separate.',
      );
    }
    final localPending = await (target.database.select(
      target.database.outboxTable,
    )..where((t) => t.status.equals('pending'))).get();
    if (localPending.isNotEmpty ||
        (target.state.hasFinancialRecords && result['status'] != 'accepted')) {
      throw StateError(
        'The account has device changes. Sync and review them before migration.',
      );
    }
    final view = result['status'] == 'accepted'
        ? LedgerCodec.decode(result['state'] as Map<String, dynamic>)
        : replay;
    final prepared = DeviceMigrationPreview(
      original.fingerprint,
      batch,
      commands,
      view,
      result['epoch'] as int,
      result['status'] == 'accepted',
    );
    _prepared = prepared;
    _preparedCommandsHash = _hash(commands);
    return prepared;
  }

  Future<void> accept(DeviceMigrationPreview preview) async {
    _guard();
    if (!identical(preview, _prepared) ||
        _hash(preview.commands) != _preparedCommandsHash) {
      throw StateError('The migration preview changed. Review it again.');
    }
    if (_busy) throw StateError('Migration is already in progress.');
    _busy = true;
    try {
      final pendingBefore = await (target.database.select(
        target.database.outboxTable,
      )..where((t) => t.status.equals('pending'))).get();
      if (pendingBefore.isNotEmpty) {
        throw StateError('Sync the account changes before migration.');
      }
      if (source.deviceLock?.enabled == true &&
          target.deviceLock?.enabled != true) {
        throw StateError('Protect the new account copy with a PIN first.');
      }
      await source.database.transaction(() async {
        final current = await _source();
        if (current.fingerprint != preview.sourceFingerprint) {
          throw StateError(
            'The device records changed. Open the preview again.',
          );
        }
        final prior = await source.database.preference('deviceMigrationClaim');
        final claim = jsonEncode({
          'owner': target.activeOwnerId,
          'batch': preview.batch,
        });
        if (prior != null && prior != claim) {
          throw StateError('Device migration belongs to another account.');
        }
        await source.database.setPreference('deviceMigrationClaim', claim);
      });
      source.deviceMigrationOwner = target.activeOwnerId;
      source.recoverySealed = true;
      await source.sync?.pauseAndWait();
      await source.pauseReminders();
      _guard();
      final response = await transport.call({
        'action': 'migrate',
        'batch': preview.batch,
        'commands': preview.commands,
        'epoch': preview.epoch,
      });
      _guard();
      await _checkDeletion(response);
      if (response['status'] != 'accepted' ||
          response['ownerId'] != target.activeOwnerId ||
          response['batch'] != preview.batch ||
          response['epoch'] != preview.epoch) {
        throw StateError(
          'Migration was not acknowledged. The original is kept; retry with this account.',
        );
      }
      final accepted = LedgerCodec.decode(
        response['state'] as Map<String, dynamic>,
      );
      PortableBackup.validateLedger(accepted);
      final cursor = BigInt.parse(response['cursor'] as String);
      await target.database.transaction(() async {
        _guard();
        final pending = await (target.database.select(
          target.database.outboxTable,
        )..where((t) => t.status.equals('pending'))).get();
        if (pending.isNotEmpty) {
          throw StateError('Account changes need review first.');
        }
        for (final command in preview.commands) {
          final op = command['op'] as String,
              kind = command['kind'] as String,
              payload = command['payload'] as Map<String, dynamic>;
          final hash = HisaabDatabase.commandPayloadHash(kind, payload);
          final prior = await (target.database.select(
            target.database.outboxTable,
          )..where((t) => t.opId.equals(op))).getSingleOrNull();
          if (prior != null && prior.payloadHash != hash) {
            throw StateError(
              'An operation identity conflicts. Records are kept.',
            );
          }
          final now = BigInt.from(DateTime.now().millisecondsSinceEpoch);
          await target.database
              .into(target.database.outboxTable)
              .insertOnConflictUpdate(
                OutboxTableCompanion.insert(
                  opId: op,
                  commandKind: kind,
                  payloadJson: jsonEncode(payload),
                  payloadHash: hash,
                  status: const Value('accepted'),
                  createdAtMs: now,
                  updatedAtMs: now,
                ),
              );
        }
        await target.database.replaceProjection(
          accepted,
          cursor: cursor,
          epoch: preview.epoch,
        );
        await target.database.setPreference(
          'deviceMigrationBatch',
          preview.batch,
        );
        await target.database.setPreference('canonicalWireCacheV2', '');
        await target.database
            .update(target.database.vaultMetaTable)
            .write(
              VaultMetaTableCompanion(
                hideAmounts: Value(source.hideAmounts),
                themePreference: Value(source.themePreference),
                hapticsEnabled: Value(source.hapticsEnabled),
                soundsEnabled: Value(source.soundsEnabled),
              ),
            );
        _guard();
      });
      await target.reloadAfterMigration();
    } finally {
      _busy = false;
    }
  }
}
