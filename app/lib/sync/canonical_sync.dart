import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local_database.dart';
import '../domain/ledger_codec.dart';
import '../domain/ledger_commands.dart';
import '../domain/ledger_engine.dart';
import '../domain/models.dart';

class SyncAccessRequired implements Exception {}

class SyncHistoryReviewRequired implements Exception {}

class SyncAdmissionRequired implements Exception {}

class RestoreReviewRequired implements Exception {
  RestoreReviewRequired(this.epoch);
  final int epoch;
}

class SyncReview {
  const SyncReview({
    required this.operationId,
    required this.kind,
    required this.reason,
    required this.payload,
  });
  final String operationId, kind, reason;
  final Map<String, dynamic> payload;
}

abstract interface class CanonicalTransport {
  Future<Map<String, dynamic>> call(Map<String, dynamic> request);
}

/// A transport's derived base is published with the durable financial projection,
/// never merely because its network request completed.
abstract interface class CanonicalProjectionCache {
  Future<void> acceptProjection(Map<String, dynamic> response);
}

class SupabaseCanonicalTransport implements CanonicalTransport {
  SupabaseCanonicalTransport(this.client, {required this.ownerId});
  final SupabaseClient client;
  final String ownerId;
  void _checkOwner() {
    if (client.auth.currentUser?.id != ownerId) throw SyncAccessRequired();
  }

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async {
    try {
      _checkOwner();
      var session = client.auth.currentSession;
      if (session?.isExpired == true) {
        await client.auth.refreshSession();
        _checkOwner();
        session = client.auth.currentSession;
      }
      if (session == null || session.user.id != ownerId) {
        throw SyncAccessRequired();
      }
      final response = await client.functions
          .invoke(
            'finance-sync',
            body: request,
            headers: {'Authorization': 'Bearer ${session.accessToken}'},
          )
          .timeout(const Duration(seconds: 20));
      _checkOwner();
      if (response.status == 401) throw SyncAccessRequired();
      if (response.status != 200) throw StateError('Sync is unavailable.');
      final data = response.data as Map<String, dynamic>;
      if (data['ownerId'] != ownerId) {
        throw StateError('Account response could not be verified.');
      }
      return data;
    } on FunctionException catch (e) {
      if (e.status == 401) throw SyncAccessRequired();
      if (e.details is Map &&
          [
            'sync_not_ready',
            'pilot_access',
          ].contains((e.details as Map)['code'])) {
        throw SyncAdmissionRequired();
      }
      rethrow;
    }
  }
}

/// Uploads durable commands, then atomically projects canonical state and
/// replays unsent commands. A conflict retains intent and never overwrites data.
class CanonicalSync extends ChangeNotifier {
  static const historyReviewMessage =
      'Online history changed unexpectedly. Keep a backup and contact support before syncing.';
  CanonicalSync({
    required this.db,
    required this.vault,
    required this.transport,
    required this.changed,
    required this.ownerId,
    required this.deleted,
  });
  final HisaabDatabase db;
  final String vault;
  final CanonicalTransport transport;
  final Future<void> Function() changed;
  final String ownerId;
  final Future<void> Function() deleted;
  bool busy = false, _closed = false, _deleted = false;
  String? error;
  bool requiresSignIn = false;
  bool historyNeedsReview = false;
  bool syncNotReady = false;
  int? recoveryEpoch;
  int pendingCount = 0, reviewCount = 0;
  int _countsGeneration = 0;
  DateTime? lastSuccess;
  Timer? _timer;
  int _failures = 0;
  bool _paused = false;
  void pause() {
    _paused = true;
    _timer?.cancel();
  }

  void resume() {
    if (_deleted) return;
    _paused = false;
    schedule();
  }

  void start() {
    schedule();
  }

  void schedule() {
    if (_closed || _paused || _deleted) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 1), run);
  }

  Future<void> refreshCounts() async {
    final generation = _countsGeneration;
    final rows = await db
        .customSelect(
          "SELECT status,count(*) AS total FROM outbox_table WHERE status IN ('pending','needsReview') GROUP BY status",
        )
        .get();
    if (generation != _countsGeneration) return;
    pendingCount = 0;
    reviewCount = 0;
    for (final row in rows) {
      if (row.read<String>('status') == 'pending') {
        pendingCount = row.read<int>('total');
      } else {
        reviewCount = row.read<int>('total');
      }
    }
    if (!_closed) notifyListeners();
  }

  void localMutationCommitted({required bool newPending}) {
    if (_closed || _deleted) return;
    if (newPending) {
      pendingCount++;
      _countsGeneration++;
    }
    notifyListeners();
    unawaited(refreshCounts().catchError((Object _) {}));
    schedule();
  }

  Future<void> _review(
    OutboxTableData item,
    String reason, {
    Map<String, dynamic>? payload,
  }) => db.transaction(() async {
    await db.setPreference('syncNeedsProjection', 'true');
    await (db.update(db.outboxTable)..where((t) => t.opId.equals(item.opId)))
        .write(const OutboxTableCompanion(status: Value('needsReview')));
    await (db.update(
      db.ledgerEntriesTable,
    )..where((t) => t.opId.equals(item.opId))).write(
      LedgerEntriesTableCompanion(
        syncStatus: Value(SyncItemStatus.needsReview.name),
      ),
    );
    await db
        .into(db.reviewCandidatesTable)
        .insertOnConflictUpdate(
          ReviewCandidatesTableCompanion.insert(
            opId: item.opId,
            reason: reason,
            payloadJson: payload == null
                ? item.payloadJson
                : jsonEncode(payload),
            serverStateJson: '{}',
            createdAtMs: BigInt.from(DateTime.now().millisecondsSinceEpoch),
          ),
        );
  });
  Future<List<SyncReview>> listReviews() => db.transaction(() async {
    final rows = await (db.select(
      db.reviewCandidatesTable,
    )..where((t) => t.resolved.equals(false))).get();
    final commands = {
      for (final r in await db.select(db.outboxTable).get())
        r.opId: r.commandKind,
    };
    return [
      for (final row in rows)
        SyncReview(
          operationId: row.opId,
          kind: commands[row.opId] ?? '',
          reason: row.reason,
          payload: jsonDecode(row.payloadJson) as Map<String, dynamic>,
        ),
    ];
  });

  Future<void> dismiss(String op) async {
    await db.transaction(() async {
      await (db.update(db.outboxTable)..where((t) => t.opId.equals(op))).write(
        const OutboxTableCompanion(status: Value('dismissed')),
      );
      await (db.update(db.reviewCandidatesTable)
            ..where((t) => t.opId.equals(op)))
          .write(const ReviewCandidatesTableCompanion(resolved: Value(true)));
    });
    await refreshCounts();
  }

  Future<void>? _active;
  void _checkResponseOwner(Map<String, dynamic> response) {
    if (response.containsKey('ownerId') && response['ownerId'] != ownerId) {
      throw StateError('Account response could not be verified.');
    }
  }

  Future<bool> _consumeDeletion(Map<String, dynamic> response) async {
    if (response['status'] != 'deleted') return false;
    if (response['ownerId'] != ownerId ||
        response['purgeDue'] is! String ||
        DateTime.tryParse(response['purgeDue'] as String) == null) {
      throw StateError('Deletion status could not be verified.');
    }
    requiresSignIn = true;
    // The callback clears this vault without waiting on its own active sync.
    // A failed cleanup retries; ordinary access failures never enter this path.
    await deleted();
    _deleted = true;
    pause();
    return true;
  }

  Future<void> run() => _active ??= _run().whenComplete(() => _active = null);
  Future<void> _run() async {
    if (_closed || busy || _paused || _deleted) return;
    _timer?.cancel();
    _timer = null;
    busy = true;
    error = null;
    historyNeedsReview = false;
    syncNotReady = false;
    notifyListeners();
    try {
      final metaBefore = await db.select(db.vaultMetaTable).getSingle();
      final needsProjection =
          await db.preference('syncNeedsProjection') == 'true';
      final before = await transport.call({
        'action': 'pull',
        'after': needsProjection ? null : metaBefore.lastCursor.toString(),
        'epoch': metaBefore.restoreEpoch,
      });
      if (_closed || await _consumeDeletion(before)) return;
      _checkResponseOwner(before);
      if (before['epoch'] != metaBefore.restoreEpoch) {
        throw RestoreReviewRequired(before['epoch'] as int);
      }
      if (before['status'] == 'history_review') {
        throw SyncHistoryReviewRequired();
      }
      if (before['status'] != 'active') {
        throw StateError('Account history could not be verified.');
      }
      final pending =
          await (db.select(db.outboxTable)
                ..where((t) => t.status.equals('pending'))
                ..orderBy([
                  (t) => OrderingTerm.asc(t.createdAtMs),
                  (t) => OrderingTerm.asc(t.rowId),
                ]))
              .get();
      for (final item in pending) {
        if (_closed) return;
        final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
        // Public 0.1.3 never uploaded finance commands. Preserve its vault's
        // selected currency when uploading that first legacy outbox.
        if (LedgerCommands.requiresCurrency(item.commandKind) &&
            !payload.containsKey('_currency')) {
          payload['_currency'] = metaBefore.currencyCode;
          await (db.update(
            db.outboxTable,
          )..where((t) => t.opId.equals(item.opId))).write(
            OutboxTableCompanion(payloadJson: Value(jsonEncode(payload))),
          );
        }
        if (item.commandKind == 'reverse_entry' && payload['date'] == null) {
          final entries = await (db.select(
            db.ledgerEntriesTable,
          )..where((t) => t.opId.equals(item.opId))).get();
          payload['date'] = entries
              .where((e) => e.kind == 'reversal')
              .firstOrNull
              ?.effectiveDate;
        }
        final result = await transport.call({
          'action': 'submit',
          'op': item.opId,
          'kind': item.commandKind,
          'payload': payload,
          'epoch': metaBefore.restoreEpoch,
        });
        if (_closed) return;
        if (await _consumeDeletion(result)) return;
        _checkResponseOwner(result);
        if (result['status'] == 'restore_review') {
          throw RestoreReviewRequired(result['epoch'] as int);
        }
        if (result['status'] == 'accepted') {
          await db.transaction(() async {
            await (db.update(db.outboxTable)
                  ..where((t) => t.opId.equals(item.opId)))
                .write(const OutboxTableCompanion(status: Value('accepted')));
            await (db.update(
              db.ledgerEntriesTable,
            )..where((t) => t.opId.equals(item.opId))).write(
              LedgerEntriesTableCompanion(
                syncStatus: Value(SyncItemStatus.accepted.name),
              ),
            );
          });
        } else if (result['status'] == 'review') {
          await _review(
            item,
            result['reason'] as String? ?? 'This change needs review.',
            payload: payload,
          );
        } else {
          throw StateError('Server did not acknowledge this operation.');
        }
      }
      final canonical = pending.isEmpty
          ? before
          : await transport.call({'action': 'pull'});
      if (_closed) return;
      if (await _consumeDeletion(canonical)) return;
      _checkResponseOwner(canonical);
      if (canonical['unchanged'] == true && pending.isEmpty) {
        requiresSignIn = false;
        recoveryEpoch = null;
        _failures = 0;
        lastSuccess = DateTime.now();
        return;
      }
      if (canonical['status'] != 'active' ||
          canonical['state'] is! Map<String, dynamic>) {
        throw StateError('Account access needs attention.');
      }
      final cursor = BigInt.parse(canonical['cursor'].toString());
      final epoch = canonical['epoch'] as int;
      await db.transaction(() async {
        final meta = await db.select(db.vaultMetaTable).getSingle();
        if (epoch != meta.restoreEpoch) {
          throw RestoreReviewRequired(epoch);
        }
        if (cursor < meta.lastCursor) {
          throw StateError(
            'Server history moved backwards. Your records are kept.',
          );
        }
        var state = LedgerCodec.decode(
          canonical['state'] as Map<String, dynamic>,
        );
        final unsent =
            await (db.select(db.outboxTable)
                  ..where((t) => t.status.equals('pending'))
                  ..orderBy([
                    (t) => OrderingTerm.asc(t.createdAtMs),
                    (t) => OrderingTerm.asc(t.rowId),
                  ]))
                .get();
        for (final item in unsent) {
          try {
            state = LedgerCommands.apply(
              state,
              item.opId,
              item.commandKind,
              jsonDecode(item.payloadJson) as Map<String, dynamic>,
            ).state;
          } catch (e) {
            await _review(
              item,
              e is DomainValidationException
                  ? e.message
                  : 'This change no longer fits the current records.',
            );
          }
        }
        final cache = transport;
        if (cache is CanonicalProjectionCache) {
          await (cache as CanonicalProjectionCache).acceptProjection(canonical);
        }
        await db.replaceProjection(state, cursor: cursor, epoch: epoch);
        await db.setPreference('syncNeedsProjection', 'false');
      });
      await changed();
      requiresSignIn = false;
      recoveryEpoch = null;
      _failures = 0;
      lastSuccess = DateTime.now();
    } on SyncAccessRequired {
      requiresSignIn = true;
      error = 'Sign in again to verify account access. Your device records are kept.';
    } on RestoreReviewRequired catch (e) {
      recoveryEpoch = e.epoch;
      error = 'The service recovered an earlier copy. Review before reconciling your device changes.';
    } on SyncAdmissionRequired {
      syncNotReady = true;
      requiresSignIn = false;
      recoveryEpoch = null;
      error = 'Account sync is not enabled for this pilot account. Your device records are kept.';
    } on SyncHistoryReviewRequired {
      historyNeedsReview = true;
      error = historyReviewMessage;
    } catch (_) {
      _failures++;
      error = 'Offline or sync unavailable. Your device changes are kept.';
    } finally {
      busy = false;
      if (!_closed) {
        if (error != null &&
            await db.preference('syncNeedsProjection') == 'true') {
          try {
            await changed();
          } catch (_) {
            /* Finance state and review intent are already durable. */
          }
        }
        await refreshCounts();
        _timer?.cancel();
        if (!_paused) {
          _timer = Timer(
            Duration(
              seconds: _failures == 0
                  ? 60
                  : (10 * (1 << _failures.clamp(0, 5))).clamp(20, 300),
            ),
            run,
          );
        }
        notifyListeners();
      }
    }
  }

  Future<void> acceptRecovery() async {
    final epoch = recoveryEpoch;
    if (epoch == null || busy) return;
    await db.transaction(() async {
      await (db.update(db.outboxTable)
            ..where((t) => t.status.equals('accepted')))
          .write(const OutboxTableCompanion(status: Value('pending')));
      await db
          .update(db.vaultMetaTable)
          .write(
            VaultMetaTableCompanion(
              restoreEpoch: Value(epoch),
              lastCursor: Value(BigInt.zero),
            ),
          );
    });
    recoveryEpoch = null;
    await run();
  }

  Future<void> stop() async {
    _closed = true;
    _timer?.cancel();
    await _active;
  }

  Future<void> pauseAndWait() async {
    pause();
    await _active;
  }
}
