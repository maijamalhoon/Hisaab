import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/recovery_identity.dart';
import '../data/portable_backup.dart';
import '../domain/ledger_codec.dart';
import '../security/vault_registry.dart';
import 'finance_controller.dart';

String _decryptRecoveryBackup((String, String) input) =>
    BackupCipher.open(input.$1, input.$2);

class RecoveryPublicationUnknown implements Exception {}

/// Builds a separate vault before changing one protected selection pointer.
/// The original database, database key, lock policy and operation IDs survive.
class VaultRecovery {
  VaultRecovery({
    required this.original,
    VaultRegistry? registry,
    Future<FinanceController> Function(VaultSlot)? openCandidate,
    String Function()? nonce,
  }) : registry = registry ?? VaultRegistry(),
       _openCandidate =
           openCandidate ?? FinanceController.openRecoveryCandidate,
       _nonce = nonce ?? FinanceController.newId;

  final FinanceController original;
  final VaultRegistry registry;
  final Future<FinanceController> Function(VaultSlot) _openCandidate;
  final String Function() _nonce;
  FinanceController? _candidate;
  VaultSlot? _slot;
  RecoveryPermit? _permit;
  BigInt? _cursor;
  int? _epoch;
  bool _busy = false, _closed = false, _publicationAttempted = false;
  Completer<void>? _workDone;
  bool _interrupted = false;
  bool fromBackup = false;
  int retainedIntentCount = 0;
  FinanceController? get preview => _candidate;
  bool get requiresReopen => _publicationAttempted;
  VaultSlot get _originalSlot =>
      VaultSlot.parse(original.activeOwnerId, original.deviceVaultId);

  Future<void> _start() async {
    if (_closed || _busy || _candidate != null || _publicationAttempted) {
      throw StateError('Start recovery again. Your records are kept.');
    }
    if (original.deviceLock?.locked != true) {
      throw StateError('Recovery starts from the locked original vault.');
    }
    _busy = true;
    _workDone = Completer<void>();
    _interrupted = false;
    try {
      await original.sealForRecovery();
      final current = await registry.read(original.activeOwnerId);
      if (current.active.id != original.deviceVaultId) {
        throw StateError('Vault selection changed. Reopen your records.');
      }
      final pending = await original.database
          .select(original.database.outboxTable)
          .get();
      retainedIntentCount = pending
          .where((r) => r.status == 'pending' || r.status == 'needsReview')
          .length;
    } catch (_) {
      _finish();
      rethrow;
    }
  }

  void _finish() {
    _busy = false;
    final done = _workDone;
    _workDone = null;
    if (done != null && !done.isCompleted) done.complete();
  }

  Future<FinanceController> _create() async {
    if (_closed) throw StateError('Recovery is closed.');
    final slot = VaultSlot.recovery(original.activeOwnerId, _nonce());
    await registry.register(original: _originalSlot, candidate: slot);
    final target = await _openCandidate(slot);
    _candidate = target;
    _slot = slot;
    if (_closed ||
        target.activeOwnerId != original.activeOwnerId ||
        target.activeVaultId != original.activeVaultId ||
        target.deviceVaultId != slot.id ||
        target.deviceLock == null) {
      throw StateError('Recovery target identity does not match.');
    }
    return target;
  }

  Future<void> _failedStage() async {
    final target = _candidate;
    _candidate = null;
    _slot = null;
    if (target != null) {
      await target.close();
      target.dispose();
    }
  }

  Future<void> prepareBackup(String encrypted, String recoveryKey) async {
    // Authenticate the backup before reading any original-vault details.
    final plaintext = await compute(_decryptRecoveryBackup, (
      encrypted,
      recoveryKey,
    ));
    // A valid key for another owner must not disclose the original's intent.
    await original.portableBackup.preview(plaintext);
    await _start();
    try {
      final target = await _create();
      final review = await target.portableBackup.preview(plaintext);
      await target.restoreBackup(review);
      fromBackup = true;
    } catch (_) {
      await _failedStage();
      rethrow;
    } finally {
      _finish();
    }
  }

  Future<void> prepareOnline(RecoveryPermit permit) async {
    permit.check(original.activeOwnerId, original.deviceVaultId);
    await _start();
    try {
      final response = await permit.pull();
      permit.check(original.activeOwnerId, original.deviceVaultId);
      await _checkDeletion(response);
      if (response['status'] != 'active' ||
          response['ownerId'] != original.activeOwnerId ||
          response['state'] is! Map<String, dynamic> ||
          response['epoch'] is! int ||
          (response['epoch'] as int) < 1 ||
          (response['epoch'] as int) > 2147483647) {
        throw StateError(
          'Online recovery could not be verified. Records are kept.',
        );
      }
      final cursor = LedgerCodec.money(response['cursor']);
      if (cursor.isNegative) {
        throw StateError('Invalid online recovery cursor.');
      }
      final wire = response['state'] as Map<String, dynamic>;
      for (final key in [
        'accounts',
        'people',
        'categories',
        'obligations',
        'budgets',
        'entries',
      ]) {
        final rows = wire[key] as List;
        final ids = rows.map((row) => (row as Map)['id']).toList();
        if (ids.any((id) => id is! String || id.isEmpty) ||
            ids.toSet().length != ids.length) {
          throw StateError(
            'Online recovery contains duplicate or invalid records.',
          );
        }
      }
      final accepted = LedgerCodec.decode(wire);
      PortableBackup.validateLedger(accepted);
      final target = await _create();
      await target.restoreAcceptedLedger(
        accepted,
        cursor: cursor,
        epoch: response['epoch'] as int,
      );
      permit.check(original.activeOwnerId, original.deviceVaultId);
      _permit = permit;
      _cursor = cursor;
      _epoch = response['epoch'] as int;
      fromBackup = false;
    } catch (_) {
      await _failedStage();
      rethrow;
    } finally {
      _finish();
    }
  }

  void invalidateIdentity() {
    if (_candidate != null) _interrupted = true;
    _permit?.invalidate();
    _candidate?.deviceLock?.lock();
  }

  Future<FinanceController> commit(String newPin) async {
    final target = _candidate;
    final slot = _slot;
    if (_closed ||
        _busy ||
        _interrupted ||
        _publicationAttempted ||
        target == null ||
        slot == null) {
      throw StateError('Review recovery before continuing.');
    }
    _busy = true;
    _workDone = Completer<void>();
    try {
      _permit?.check(original.activeOwnerId, original.deviceVaultId);
      await target.deviceLock!.configure(newPin);
      if (!target.deviceLock!.enabled) {
        throw StateError('Protect the new vault with a PIN.');
      }
      final permit = _permit;
      if (permit != null) {
        final current = await permit.pull(
          after: _cursor.toString(),
          epoch: _epoch,
        );
        await _checkDeletion(current);
        if (current['status'] != 'active' ||
            current['ownerId'] != original.activeOwnerId ||
            current['cursor'] != _cursor.toString() ||
            current['epoch'] != _epoch) {
          throw StateError(
            'Online records changed. Start recovery again to review them.',
          );
        }
        await permit.adopt();
        permit.consume(original.activeOwnerId, original.deviceVaultId);
      }
      if (_closed || _interrupted) {
        throw StateError('Verify recovery again after leaving the app.');
      }
      // Any ambiguous storage failure requires reopening the verified pointer.
      // Never remove the candidate or silently fall back after this boundary.
      _publicationAttempted = true;
      try {
        await registry.publish(original: _originalSlot, candidate: slot);
      } catch (_) {
        throw RecoveryPublicationUnknown();
      }
      _candidate = null; // Ownership transfers to the caller after publication.
      _closed = true;
      return target;
    } finally {
      _finish();
    }
  }

  Future<void> cancel() async {
    _closed = true;
    invalidateIdentity();
    await _workDone?.future;
    await _failedStage();
    if (!_publicationAttempted) await original.resumeAfterRecovery();
  }

  Future<void> _checkDeletion(Map<String, dynamic> response) async {
    if (response['status'] == 'deleted') {
      await original.acceptVerifiedDeletion(response);
      throw StateError('This account was deleted. Recovery is blocked.');
    }
  }
}
