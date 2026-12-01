import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;

import '../data/local_database.dart';
import '../domain/models.dart';

class SyncResult {
  const SyncResult({
    required this.pushedCount,
    required this.reviewCount,
    required this.pulledGroups,
    required this.vaultDeleted,
    this.error,
  });

  final int pushedCount;
  final int reviewCount;
  final int pulledGroups;
  final bool vaultDeleted;
  final String? error;
}

abstract interface class SyncTransport {
  Future<Map<String, dynamic>> bootstrapVault({required String currencyCode});

  Future<Map<String, dynamic>> submitCommand({
    required String opId,
    required String commandKind,
    required Map<String, Object?> payload,
  });

  Future<Map<String, dynamic>> pullChanges({
    required BigInt afterCursor,
    int limit = 100,
  });

  Future<Map<String, dynamic>> requestAccountDeletion();
}

/// Disconnected HTTP/RPC scaffold targeting Supabase PostgREST RPC endpoints.
class SupabaseSyncTransport implements SyncTransport {
  SupabaseSyncTransport({
    required this.supabaseUrl,
    required this.anonKey,
    required this.accessTokenProvider,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String supabaseUrl;
  final String anonKey;
  final Future<String?> Function() accessTokenProvider;
  final http.Client _client;

  Future<Map<String, dynamic>> _callRpc(
    String fnName,
    Map<String, Object?> body,
  ) async {
    final token = await accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw StateError('Not signed in.');
    }
    final uri = Uri.parse('$supabaseUrl/rest/v1/rpc/$fnName');
    final resp = await _client.post(
      uri,
      headers: {
        'apikey': anonKey,
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Content-Profile': 'hisaab',
      },
      body: jsonEncode(body),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('RPC $fnName failed (${resp.statusCode}).');
    }
    final decoded = jsonDecode(resp.body);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};
  }

  @override
  Future<Map<String, dynamic>> bootstrapVault({required String currencyCode}) =>
      _callRpc('bootstrap_vault', {'p_currency_code': currencyCode});

  @override
  Future<Map<String, dynamic>> submitCommand({
    required String opId,
    required String commandKind,
    required Map<String, Object?> payload,
  }) => _callRpc('submit_command', {
    'p_op_id': opId,
    'p_command_kind': commandKind,
    'p_payload': payload,
  });

  @override
  Future<Map<String, dynamic>> pullChanges({
    required BigInt afterCursor,
    int limit = 100,
  }) => _callRpc('pull_changes', {
    'p_after_cursor': afterCursor.toString(),
    'p_limit': limit,
  });

  @override
  Future<Map<String, dynamic>> requestAccountDeletion() =>
      _callRpc('request_account_deletion', {});
}

/// Coordinates outbox upload, idempotent ack handling, conflict review retention,
/// and ordered cursor pull over [HisaabDatabase].
class SyncCoordinator {
  SyncCoordinator({required this.db, required this.transport});

  final HisaabDatabase db;
  final SyncTransport transport;

  Future<SyncResult> syncVault({required String vaultId}) async {
    var pushed = 0;
    var reviews = 0;
    const pulled = 0;

    try {
      final pending =
          await (db.select(db.outboxTable)
                ..where((t) => t.status.equals('pending'))
                ..orderBy([(t) => OrderingTerm.asc(t.createdAtMs)]))
              .get();

      for (final item in pending) {
        final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
        final resp = await transport.submitCommand(
          opId: item.opId,
          commandKind: item.commandKind,
          payload: payload.cast<String, Object?>(),
        );
        final status = resp['status'];
        if (status != 'accepted' && status != 'review') {
          // Keep this operation and dependent operations pending. A successful
          // HTTP response alone is not a financial acknowledgment.
          throw StateError('The server did not accept the pending command.');
        }
        final nowMs = BigInt.from(DateTime.now().millisecondsSinceEpoch);

        await db.transaction(() async {
          if (status == 'review') {
            reviews++;
            await (db.update(
              db.outboxTable,
            )..where((t) => t.opId.equals(item.opId))).write(
              OutboxTableCompanion(
                status: const Value('needsReview'),
                updatedAtMs: Value(nowMs),
              ),
            );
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
                    reason: (resp['reason'] as String?) ?? 'conflict_review',
                    payloadJson: item.payloadJson,
                    serverStateJson: jsonEncode(resp),
                    createdAtMs: nowMs,
                  ),
                );
          } else {
            pushed++;
            await (db.update(
              db.outboxTable,
            )..where((t) => t.opId.equals(item.opId))).write(
              OutboxTableCompanion(
                status: const Value('accepted'),
                updatedAtMs: Value(nowMs),
              ),
            );
            await (db.update(
              db.ledgerEntriesTable,
            )..where((t) => t.opId.equals(item.opId))).write(
              LedgerEntriesTableCompanion(
                syncStatus: Value(SyncItemStatus.accepted.name),
              ),
            );
          }
        });
      }

      final meta = await (db.select(
        db.vaultMetaTable,
      )..where((t) => t.vaultId.equals(vaultId))).getSingle();

      final pull = await transport.pullChanges(afterCursor: meta.lastCursor);
      final vaultStatus = pull['status'];
      if (vaultStatus == 'deleting' || vaultStatus == 'deleted') {
        await _clearLocalVaultData(vaultId);
        return SyncResult(
          pushedCount: pushed,
          reviewCount: reviews,
          pulledGroups: 0,
          vaultDeleted: true,
        );
      }
      if (vaultStatus != 'active') {
        throw StateError('The server did not confirm an active vault.');
      }

      final groups = (pull['groups'] as List<dynamic>? ?? const []);
      final epoch =
          (pull['restore_epoch'] as num?)?.toInt() ?? meta.restoreEpoch;
      if (epoch != meta.restoreEpoch) {
        throw StateError('Restored vault requires explicit reconciliation.');
      }
      // A transactional server-group projector does not exist yet. Never claim
      // records were applied or checkpoint a high watermark while ignoring them.
      if (groups.isNotEmpty) {
        throw StateError(
          'Incoming changes require the unimplemented projector.',
        );
      }
      final latest = pull['latest_cursor'];
      if (latest != null && BigInt.parse(latest.toString()) > meta.lastCursor) {
        throw StateError(
          'The server cursor advanced without delivered changes.',
        );
      }

      return SyncResult(
        pushedCount: pushed,
        reviewCount: reviews,
        pulledGroups: pulled,
        vaultDeleted: false,
      );
    } catch (e) {
      return SyncResult(
        pushedCount: pushed,
        reviewCount: reviews,
        pulledGroups: pulled,
        vaultDeleted: false,
        error: e.toString(),
      );
    }
  }

  Future<void> _clearLocalVaultData(String vaultId) async {
    await db.transaction(() async {
      await db.delete(db.accountsTable).go();
      await db.delete(db.peopleTable).go();
      await db.delete(db.obligationsTable).go();
      await db.delete(db.categoriesTable).go();
      await db.delete(db.budgetRulesTable).go();
      await db.delete(db.budgetAlertsSentTable).go();
      await db.delete(db.ledgerEntriesTable).go();
      await db.delete(db.outboxTable).go();
      await db.delete(db.reviewCandidatesTable).go();
      await db.delete(db.remindersTable).go();
      await (db.update(db.vaultMetaTable)
            ..where((t) => t.vaultId.equals(vaultId)))
          .write(const VaultMetaTableCompanion(vaultStatus: Value('deleted')));
    });
  }
}
