import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart'
    show GCMBlockCipher, AESEngine, AEADParameters, KeyParameter;

import '../domain/ledger_engine.dart';
import '../domain/money.dart';
import '../domain/models.dart';
import 'local_database.dart';

class BackupProblem implements Exception {
  const BackupProblem(this.message);
  final String message;
}

/// Standard AES-256-GCM, a fresh nonce and a random 256-bit recovery key.
/// Short app PINs/passphrases are deliberately not accepted as encryption keys.
class BackupCipher {
  static const maxBytes = 32 * 1024 * 1024;
  static final _aad = Uint8List.fromList(
    utf8.encode('Hisaab portable backup / AES-256-GCM / v1'),
  );
  static Uint8List _random(int size) {
    final rng = Random.secure();
    return Uint8List.fromList(List.generate(size, (_) => rng.nextInt(256)));
  }

  static String newRecoveryKey() => 'HISAAB1-${base64UrlEncode(_random(32))}';
  static Uint8List _key(String value) {
    try {
      if (!value.startsWith('HISAAB1-')) throw const FormatException();
      final decoded = base64Url.decode(value.substring(8).trim());
      if (decoded.length != 32) throw const FormatException();
      return decoded;
    } on FormatException {
      throw const BackupProblem(
        'Paste the complete recovery key saved with this backup.',
      );
    }
  }

  static String seal(String snapshot, String recoveryKey) {
    final plain = Uint8List.fromList(utf8.encode(snapshot));
    if (plain.length > maxBytes) {
      throw const BackupProblem('This backup exceeds the supported size.');
    }
    final nonce = _random(12);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(_key(recoveryKey)), 128, nonce, _aad),
      );
    return jsonEncode({
      'format': 'hisaab-backup',
      'version': 1,
      'cipher': 'AES-256-GCM',
      'nonce': base64Encode(nonce),
      'data': base64Encode(cipher.process(plain)),
    });
  }

  static String open(String envelope, String recoveryKey) {
    if (utf8.encode(envelope).length > maxBytes * 2) {
      throw const BackupProblem('This file exceeds the supported size.');
    }
    try {
      final d = jsonDecode(envelope) as Map<String, dynamic>;
      if (d['format'] != 'hisaab-backup' ||
          d['version'] != 1 ||
          d['cipher'] != 'AES-256-GCM') {
        throw const FormatException();
      }
      final nonce = base64Decode(d['nonce'] as String),
          data = base64Decode(d['data'] as String);
      if (nonce.length != 12 ||
          data.length < 16 ||
          data.length > maxBytes + 16) {
        throw const FormatException();
      }
      final cipher = GCMBlockCipher(AESEngine())
        ..init(
          false,
          AEADParameters(KeyParameter(_key(recoveryKey)), 128, nonce, _aad),
        );
      return utf8.decode(cipher.process(data));
    } on BackupProblem {
      rethrow;
    } catch (_) {
      throw const BackupProblem(
        'The recovery key is incorrect or this backup is damaged.',
      );
    }
  }
}

class BackupPreview {
  const BackupPreview({
    required this.document,
    required this.digest,
    required this.counts,
    required this.currency,
    required this.alreadyPresent,
    required this.targetHasRecords,
  });
  final Map<String, dynamic> document;
  final String digest;
  final Map<String, int> counts;
  final String currency;
  final bool alreadyPresent, targetHasRecords;
}

class PortableBackup {
  PortableBackup(this.db, {required this.vaultId, required this.ownerId});
  final HisaabDatabase db;
  final String vaultId, ownerId;
  Future<Map<String, Map<String, bool>>> _schema() async {
    final result = <String, Map<String, bool>>{};
    for (final table in db.allTables) {
      final name = table.actualTableName;
      final info = await db.customSelect('PRAGMA table_info("$name")').get();
      result[name] = {
        for (final row in info)
          row.read<String>('name'): row
              .read<String>('type')
              .toUpperCase()
              .contains('INT'),
      };
    }
    return result;
  }

  Future<Map<String, dynamic>> _tables() async {
    final result = <String, dynamic>{};
    for (final table in db.allTables) {
      final rows = await db
          .customSelect('SELECT * FROM "${table.actualTableName}"')
          .get();
      result[table.actualTableName] = [
        for (final row in rows)
          {
            for (final cell in row.data.entries)
              cell.key: cell.value is int || cell.value is BigInt
                  ? cell.value.toString()
                  : cell.value,
          },
      ];
    }
    return result;
  }

  Future<String> snapshot() => db.transaction(
    () async => jsonEncode({
      'format': 'hisaab-snapshot',
      'version': 1,
      'schemaVersion': db.schemaVersion,
      'id': base64UrlEncode(BackupCipher._random(16)),
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'vaultId': vaultId,
      'ownerId': ownerId,
      'tables': await _tables(),
      'profile': jsonDecode(await db.preference('syncedProfile') ?? '{}'),
    }),
  );

  Future<BackupPreview> preview(String plaintext) async {
    if (utf8.encode(plaintext).length > BackupCipher.maxBytes) {
      throw const BackupProblem('This backup exceeds the supported size.');
    }
    Map<String, dynamic> d;
    try {
      d = jsonDecode(plaintext) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupProblem('This is not a supported backup.');
    }
    if (d['format'] != 'hisaab-snapshot' ||
        d['version'] != 1 ||
        !{1, db.schemaVersion}.contains(d['schemaVersion'])) {
      throw const BackupProblem(
        'This backup needs a compatible Hisaab version.',
      );
    }
    if (d['ownerId'] != ownerId || d['vaultId'] != vaultId) {
      throw const BackupProblem(
        'Sign in to the account that created this backup.',
      );
    }
    final schema = await _schema();
    if (d['tables'] is! Map<String, dynamic>) {
      throw const BackupProblem('Missing backup records.');
    }
    final tables = d['tables'] as Map<String, dynamic>;
    if (tables.length != schema.length ||
        !schema.keys.every(tables.containsKey)) {
      throw const BackupProblem('Backup tables do not match this app version.');
    }
    for (final table in schema.entries) {
      final rows = tables[table.key];
      if (rows is! List) throw const BackupProblem('Invalid backup records.');
      for (final row in rows) {
        if (row is! Map<String, dynamic> ||
            row.length != table.value.length ||
            !table.value.keys.every(row.containsKey)) {
          throw const BackupProblem('Invalid backup columns.');
        }
        for (final column in table.value.entries) {
          final value = row[column.key];
          if (value == null) continue;
          if (value is! String) {
            throw const BackupProblem('Invalid backup values.');
          }
          if (column.value) {
            if (!RegExp(r'^-?[0-9]+$').hasMatch(value)) {
              throw const BackupProblem('Invalid integer in backup.');
            }
            final number = BigInt.parse(value);
            if (number < BigInt.parse('-9223372036854775808') ||
                number > BigInt.parse('9223372036854775807')) {
              throw const BackupProblem(
                'Backup amount exceeds the supported range.',
              );
            }
          }
        }
      }
    }
    final metadata = tables['vault_meta_table'] as List;
    if (metadata.length != 1 ||
        metadata.single['owner_id'] != ownerId ||
        metadata.single['vault_id'] != vaultId) {
      throw const BackupProblem('Backup ownership does not match.');
    }
    if (metadata.single['vault_status'] != 'active' ||
        metadata.single['minor_digits'] != '2' ||
        !const [
          'PKR',
          'USD',
          'EUR',
          'GBP',
          'AED',
          'SAR',
          'INR',
        ].contains(metadata.single['currency_code'])) {
      throw const BackupProblem(
        'Backup currency or account state is unsupported.',
      );
    }
    final current = await _tables();
    bool hasRows(String table) => (current[table] as List).isNotEmpty;
    final hasRecords =
        [
          'accounts_table',
          'people_table',
          'obligations_table',
          'ledger_entries_table',
          'budget_rules_table',
          'budget_alerts_sent_table',
          'review_candidates_table',
          'reminders_table',
        ].any(hasRows) ||
        (current['categories_table'] as List).any((r) {
          final initial = LedgerState.withDefaults().categories[r['id']];
          return initial == null ||
              r['name'] != initial.name ||
              r['icon_key'] != initial.iconKey ||
              r['color_hex'] != initial.colorHex ||
              r['archived'] != '0' ||
              r['revision'] != '1';
        }) ||
        (current['outbox_table'] as List).any(
          (r) => r['command_kind'] != 'set_currency',
        );
    for (final row in tables['outbox_table'] as List) {
      try {
        final payload =
            jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
        if (HisaabDatabase.commandPayloadHash(
              row['command_kind'] as String,
              payload,
            ) !=
            row['payload_hash']) {
          throw const FormatException();
        }
      } catch (_) {
        throw const BackupProblem(
          'Backup contains a changed pending operation.',
        );
      }
    }
    final sourceOps = (tables['outbox_table'] as List)
        .map((r) => r['op_id'])
        .toSet();
    final currentOps = (current['outbox_table'] as List)
        .map((r) => r['op_id'])
        .toSet();
    final duplicate = sourceOps.isNotEmpty && currentOps.containsAll(sourceOps);
    return BackupPreview(
      document: d,
      digest: sha256.convert(utf8.encode(jsonEncode(d))).toString(),
      counts: {
        for (final table in tables.entries)
          table.key: (table.value as List).length,
      },
      currency: metadata.single['currency_code'] as String,
      alreadyPresent: duplicate,
      targetHasRecords: hasRecords,
    );
  }

  Future<String> readableReport() => db.transaction(() async {
    final state = await db.loadLedgerState(vaultId: vaultId);
    const escape = HtmlEscape();
    String e(Object? value) => escape.convert(value?.toString() ?? '');
    String amount(BigInt? value) =>
        value == null ? '' : MoneyCodec.toDecimalString(value);
    String table(
      String title,
      List<String> columns,
      Iterable<List<Object?>> rows,
    ) =>
        '<h2>${e(title)}</h2><table><thead><tr>${columns.map((c) => '<th>${e(c)}</th>').join()}</tr></thead><tbody>${rows.map((r) => '<tr>${r.map((v) => '<td>${e(v)}</td>').join()}</tr>').join()}</tbody></table>';
    final totals = state.computeHomeTotals();
    final body = StringBuffer(
      '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Hisaab financial export</title><style>body{font:16px system-ui,sans-serif;color:#28213d;max-width:1200px;margin:32px auto;padding:16px}h1,h2{color:#7050e8}table{border-collapse:collapse;display:block;overflow-x:auto;width:100%;margin-bottom:32px}th,td{text-align:left;vertical-align:top;padding:10px;border-bottom:1px solid #ddd;white-space:pre-wrap}th{background:#f3eefb}p{line-height:1.6}</style><h1>Hisaab · financial export</h1><p>Currency: ${e(state.currencyCode)}. Created ${e(DateTime.now().toUtc().toIso8601String())}. All amounts are exact decimal values. This readable file is unencrypted and is not a restorable backup.</p>',
    );
    body.write(
      table(
        'Your current picture',
        [
          'Bank and cash',
          'You are owed',
          'You owe',
          'Savings',
          'Investments',
          'Net worth',
        ],
        [
          [
            amount(totals.bankAndCashMinor),
            amount(totals.owedToYouMinor),
            amount(totals.youOweMinor),
            amount(totals.savingsMinor),
            amount(totals.investmentsMinor),
            amount(totals.netWorthMinor),
          ],
        ],
      ),
    );
    body.write(
      table(
        'Accounts',
        ['Name', 'Type', 'Balance', 'Opened', 'Last valued', 'Archived'],
        state.accounts.values.map(
          (a) => [
            a.name,
            a.kind.name,
            amount(a.balanceMinor),
            a.openingDate,
            a.lastValuationDate,
            a.archived,
          ],
        ),
      ),
    );
    body.write(
      table(
        'People',
        ['Name', 'Relationship', 'Owes you', 'You owe', 'Archived'],
        state.people.values.map((p) {
          final summary = state.personSummary(p.id);
          return [
            p.name,
            p.relationship,
            amount(summary.owedToYouMinor),
            amount(summary.youOweMinor),
            p.archived,
          ];
        }),
      ),
    );
    body.write(
      table(
        'Debts and one-time bills',
        [
          'Person',
          'Title',
          'Direction',
          'Origin',
          'Original',
          'Remaining',
          'Created',
          'Due',
          'Category',
          'Archived',
        ],
        state.obligations.values.map(
          (o) => [
            state.people[o.personId]?.name,
            o.title,
            o.direction.name,
            o.origin.name,
            amount(o.originalMinor),
            amount(o.remainingMinor),
            o.createdDate,
            o.dueDate,
            state.categories[o.defaultCategoryId]?.name,
            o.archived,
          ],
        ),
      ),
    );
    body.write(
      table(
        'Complete history',
        [
          'Date',
          'Movement',
          'Amount',
          'From/account',
          'To account',
          'Person',
          'Category',
          'Own cost',
          'Recoverable',
          'Net-worth change',
          'Allocated',
          'Note',
          'Reversed',
          'Entry ID',
        ],
        state.entries.map(
          (r) => [
            r.effectiveDate,
            r.kind.name.replaceAllMapped(
              RegExp(r'[A-Z]'),
              (m) => ' ${m[0]!.toLowerCase()}',
            ),
            amount(r.amountMinor),
            state.accounts[r.accountId]?.name,
            state.accounts[r.counterAccountId]?.name,
            state.people[r.personId]?.name,
            state.categories[state.effectiveCategoryOf(r)]?.name,
            amount(r.ownCostMinor),
            amount(r.recoverableMinor),
            amount(r.netWorthDeltaMinor),
            r.allocations
                .map(
                  (a) =>
                      '${state.obligations[a.obligationId]?.title ?? a.obligationId}: ${amount(a.amountMinor)}',
                )
                .join('\n'),
            r.note,
            r.isReversed,
            r.id,
          ],
        ),
      ),
    );
    body.write(
      table(
        'Budget history',
        ['Category', 'Effective month', 'Limit', 'Month only'],
        state.budgetRules.map(
          (b) => [
            state.categories[b.categoryId]?.name,
            b.effectiveMonth,
            amount(b.limitMinor),
            b.isSingleMonthOverride,
          ],
        ),
      ),
    );
    body.write(
      '<p>Transfers and loan principal are not earned income or spending. Investment valuation entries are total values; their net-worth change is listed separately. Reversed entries remain in history. Keep this export private.</p></html>',
    );
    return body.toString();
  });

  /// Restore only into an empty financial space. Existing records are never
  /// silently replaced or merged. Every original operation ID is retained.
  Future<LedgerState> restore(BackupPreview review) => db.transaction(() async {
    final meta = await db.select(db.vaultMetaTable).getSingle();
    if (meta.vaultStatus != 'active') {
      throw const BackupProblem('Account deleted.');
    }
    final fresh = await preview(jsonEncode(review.document));
    if (fresh.digest != review.digest) {
      throw const BackupProblem(
        'The backup changed after preview. Open it again.',
      );
    }
    if (fresh.alreadyPresent) {
      throw const BackupProblem('These records are already on this device.');
    }
    if (fresh.targetHasRecords) {
      throw const BackupProblem(
        'Restore needs an empty financial space. Your current records were kept.',
      );
    }
    final schema = await _schema();
    for (final name in schema.keys.toList().reversed) {
      await db.customStatement('DELETE FROM "$name"');
    }
    final tables = review.document['tables'] as Map<String, dynamic>;
    for (final table in schema.entries) {
      for (final row in tables[table.key] as List) {
        final columns = table.value.keys.toList();
        final values = [
          for (final col in columns)
            row[col] == null
                ? null
                : table.value[col]!
                ? int.parse(row[col] as String)
                : row[col],
        ];
        await db.customStatement(
          'INSERT INTO "${table.key}" (${columns.map((c) => '"$c"').join(',')}) VALUES (${List.filled(columns.length, '?').join(',')})',
          values,
        );
      }
    }
    // Ask before re-enabling reminder delivery on a restored device.
    await db.customStatement('UPDATE reminders_table SET enabled=0');
    await db.setPreference('budgetAlerts', 'false');
    // Inline bounded PNGs travel inside the authenticated encrypted snapshot;
    // arbitrary file paths from historical formats are never imported.
    await db.customStatement(
      "UPDATE people_table SET photo_path=NULL WHERE photo_path IS NOT NULL AND photo_path NOT LIKE 'data:image;base64,%'",
    );
    final profile = review.document['profile'];
    if (profile is Map<String, dynamic> && profile.isNotEmpty) {
      LedgerState.withDefaults().updateProfile(
        name: profile['name'] as String,
        color: profile['color'] as String,
        photo: profile['photo'] as String?,
        avatarSeed: profile['avatarSeed'] as int? ?? 0,
      );
      if (profile['revision'] is! int || (profile['revision'] as int) < 1) {
        throw const BackupProblem('Invalid profile revision.');
      }
      await db.setPreference('syncedProfile', jsonEncode(profile));
      await db.setPreference('canonicalWireCacheV2', '');
      await db.setPreference('profileName', profile['name'] as String);
      await db.setPreference('profileColor', profile['color'] as String);
      await db.setPreference('profilePhoto', profile['photo'] as String? ?? '');
    }
    final state = await db.loadLedgerState(vaultId: vaultId);
    validateLedger(
      state,
      pendingOperationIds: (tables['outbox_table'] as List)
          .map((r) => r['op_id'] as String)
          .toSet(),
    );
    return state;
  });

  /// Shared relationship/date checks for backup import and accepted recovery.
  /// Ownership and target-emptiness checks remain at their existing boundaries.
  static void validateLedger(
    LedgerState state, {
    Set<String> pendingOperationIds = const {},
  }) {
    if (!const [
      'PKR',
      'USD',
      'EUR',
      'GBP',
      'AED',
      'SAR',
      'INR',
    ].contains(state.currencyCode)) {
      throw const BackupProblem('Unsupported recovery currency.');
    }
    if (state.profile.isNotEmpty) {
      final profile = state.profile;
      LedgerState.withDefaults().updateProfile(
        name: profile['name'] as String,
        color: profile['color'] as String,
        photo: profile['photo'] as String?,
        avatarSeed: profile['avatarSeed'] as int? ?? 0,
      );
      if (profile['revision'] is! int || (profile['revision'] as int) < 1) {
        throw const BackupProblem('Invalid profile revision.');
      }
    }
    for (final person in state.people.values) {
      LedgerState.validatePhoto(person.photoPath);
    }
    for (final a in state.accounts.values) {
      if (a.kind != AccountKind.bank && a.balanceMinor.isNegative) {
        throw const BackupProblem('Backup has an invalid account balance.');
      }
      _date(a.openingDate);
      if (a.lastValuationDate != null) _date(a.lastValuationDate!);
    }
    for (final ob in state.obligations.values) {
      if (ob.originalMinor <= BigInt.zero ||
          ob.remainingMinor < BigInt.zero ||
          ob.remainingMinor > ob.originalMinor) {
        throw const BackupProblem('Backup has invalid payment balances.');
      }
      _date(ob.createdDate);
      if (ob.dueDate != null) _date(ob.dueDate!);
      if ((!ob.isBill && !state.people.containsKey(ob.personId)) ||
          (ob.isBill && ob.direction != ObligationDirection.payable) ||
          (ob.defaultCategoryId != null &&
              !state.categories.containsKey(ob.defaultCategoryId))) {
        throw const BackupProblem('Backup has an unlinked obligation.');
      }
    }
    for (final rule in state.budgetRules) {
      if (!state.categories.containsKey(rule.categoryId) ||
          rule.limitMinor <= BigInt.zero) {
        throw const BackupProblem('Backup has an invalid budget.');
      }
      _date('${rule.effectiveMonth}-01');
    }
    final entryIds = state.entries.map((e) => e.id).toSet();
    final operationIds = pendingOperationIds;
    if (entryIds.length != state.entries.length) {
      throw const BackupProblem('Backup has duplicate financial records.');
    }
    final sequences = <int>{};
    for (final entry in state.entries) {
      _date(entry.effectiveDate);
      // Incoming accepted entries can originate on another device. Only local
      // and pending entries require an original local outbox command.
      if ((!operationIds.contains(entry.opId) &&
              entry.syncStatus != SyncItemStatus.accepted) ||
          !sequences.add(entry.seq) ||
          entry.seq < 1 ||
          (entry.accountId != null &&
              !state.accounts.containsKey(entry.accountId)) ||
          (entry.counterAccountId != null &&
              !state.accounts.containsKey(entry.counterAccountId)) ||
          (entry.personId != null &&
              !state.people.containsKey(entry.personId)) ||
          (entry.categoryId != null &&
              !state.categories.containsKey(entry.categoryId)) ||
          (entry.obligationId != null &&
              !state.obligations.containsKey(entry.obligationId)) ||
          (entry.excessObligationId != null &&
              !state.obligations.containsKey(entry.excessObligationId)) ||
          (entry.reversedEntryId != null &&
              !entryIds.contains(entry.reversedEntryId)) ||
          entry.allocations.any(
            (a) =>
                !state.obligations.containsKey(a.obligationId) ||
                a.amountMinor <= BigInt.zero,
          )) {
        throw const BackupProblem('Backup has an unlinked financial record.');
      }
    }
  }

  static void _date(String value) {
    final parsed = DateTime.tryParse(value);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
        parsed == null ||
        parsed.toIso8601String().substring(0, 10) != value) {
      throw const BackupProblem('Backup has an invalid calendar date.');
    }
  }
}
