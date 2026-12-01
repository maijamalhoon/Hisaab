import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/local_database.dart';
import '../domain/ledger_engine.dart';
import '../domain/models.dart';

enum MovementKind { expense, income, lend, borrow, receive, repay, transfer }

/// One local alpha vault. Cloud identity/sync are deliberately not connected yet.
class FinanceController extends ChangeNotifier {
  FinanceController._(this.database, this.state, {required this.isDemo});

  final HisaabDatabase database;
  final bool isDemo;
  LedgerState state;
  bool saving = false;
  bool hideAmounts = false;
  bool hapticsEnabled = true;
  static const vaultId = 'alpha-local-v1';
  static const ownerId = 'local-device-profile';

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

  static Future<FinanceController> openDevice() async {
    final folder = await getApplicationSupportDirectory();
    final file = File(p.join(folder.path, 'alpha-local-v1.sqlite'));
    const store = FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
    );
    var key = await store.read(key: 'hisaab.alpha.v1.database-key');
    if (key == null) {
      if (await file.exists()) {
        throw StateError(
          'The saved vault key is unavailable. Your data has '
          'been kept. Restore device access before trying again.',
        );
      }
      key = '${newId()}${newId()}';
      await store.write(key: 'hisaab.alpha.v1.database-key', value: key);
      if (await store.read(key: 'hisaab.alpha.v1.database-key') != key) {
        throw StateError('Protected key storage could not be verified.');
      }
    }
    final db = HisaabDatabase(
      HisaabDatabase.openEncrypted(file, hexKey64: key),
    );
    try {
      return await attach(db);
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  static Future<FinanceController> attach(
    HisaabDatabase db, {
    bool isDemo = false,
  }) async {
    await db.initializeVaultIfNeeded(
      vaultId: vaultId,
      ownerId: ownerId,
      currencyCode: 'PKR',
    );
    final result = FinanceController._(
      db,
      await db.loadLedgerState(vaultId: vaultId),
      isDemo: isDemo,
    );
    final meta = await db.select(db.vaultMetaTable).getSingle();
    result.hideAmounts = meta.hideAmounts;
    result.hapticsEnabled = meta.hapticsEnabled;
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
    await controller.addPerson('Ahsaan', 'Brother');
    await controller.addPerson('Sara', 'Friend');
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
    Map<String, Object?> payload,
    LedgerApplyResult Function(LedgerState, String) transform, {
    String? operationId,
  }) async {
    if (saving) throw StateError('A save is already in progress.');
    final id = operationId ?? newId();
    saving = true;
    notifyListeners();
    try {
      final result = await database.commitMutation(
        vaultId: vaultId,
        opId: id,
        commandKind: kind,
        payload: payload,
        apply: (current) => transform(current, id),
      );
      state = result.state;
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  Future<void> setCurrency(String currency) {
    final id = newId();
    return _apply(
      'set_currency',
      {'currencyCode': currency},
      (s, _) => LedgerApplyResult(state: s.changeCurrency(currency)),
      operationId: id,
    );
  }

  Future<void> addAccount(
    String name,
    AccountKind kind,
    BigInt balance,
    String date, {
    String? operationId,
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
      (s, op) => s.createAccount(
        accountId: accountId,
        opId: op,
        name: name,
        kind: kind,
        openingBalanceMinor: balance,
        openingDate: date,
      ),
      operationId: id,
    );
  }

  Future<void> addPerson(
    String name,
    String relationship, {
    String? operationId,
  }) {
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
      avatarColorHex: colors[seed % colors.length],
      avatarSeed: seed,
    );
    return _apply(
      'upsert_person',
      {
        'id': personId,
        'name': person.name,
        'relationship': person.relationship,
        'avatarColorHex': person.avatarColorHex,
        'avatarSeed': seed,
      },
      (s, _) => LedgerApplyResult(state: s.upsertPerson(person)),
      operationId: id,
    );
  }

  Future<void> record({
    required MovementKind kind,
    required String accountId,
    required BigInt amount,
    required String date,
    String? personId,
    String? categoryId,
    String? toAccountId,
    String note = '',
    List<PaymentAllocation>? allocations,
    bool confirmExcess = false,
    String? operationId,
  }) {
    final id = operationId ?? newId();
    return _apply(
      kind.name,
      {
        'accountId': accountId,
        'amountMinor': amount.toString(),
        'date': date,
        'personId': personId,
        'categoryId': categoryId,
        'toAccountId': toAccountId,
        'note': note,
        'confirmExcess': confirmExcess,
        'allocations': allocations
            ?.map(
              (a) => {
                'obligationId': a.obligationId,
                'amountMinor': a.amountMinor.toString(),
              },
            )
            .toList(),
      },
      (s, op) {
        return switch (kind) {
          MovementKind.income => s.recordIncome(
            opId: op,
            accountId: accountId,
            amountMinor: amount,
            effectiveDate: date,
            note: note,
          ),
          MovementKind.expense => s.recordExpense(
            opId: op,
            accountId: accountId,
            amountMinor: amount,
            effectiveDate: date,
            note: note,
            categoryId: categoryId,
          ),
          MovementKind.lend || MovementKind.borrow => s.recordNewLoan(
            opId: op,
            obligationId: 'ob_$op',
            personId: personId!,
            accountId: accountId,
            direction: kind == MovementKind.lend
                ? ObligationDirection.receivable
                : ObligationDirection.payable,
            amountMinor: amount,
            effectiveDate: date,
            note: note,
          ),
          MovementKind.receive || MovementKind.repay => s.recordSettlement(
            opId: op,
            personId: personId!,
            accountId: accountId,
            direction: kind == MovementKind.receive
                ? ObligationDirection.receivable
                : ObligationDirection.payable,
            amountMinor: amount,
            effectiveDate: date,
            allocations: allocations,
            confirmExcessSplit: confirmExcess,
            note: note,
          ),
          MovementKind.transfer => s.recordTransfer(
            opId: op,
            fromAccountId: accountId,
            toAccountId: toAccountId!,
            amountMinor: amount,
            effectiveDate: date,
            note: note,
          ),
        };
      },
      operationId: id,
    );
  }

  Future<void> reverse(String entryId, String reason) {
    final id = newId();
    return _apply(
      'reverse_entry',
      {'entryId': entryId, 'reason': reason},
      (s, op) => s.reverseEntry(
        opId: op,
        entryId: entryId,
        effectiveDate: today(),
        reason: reason,
      ),
      operationId: id,
    );
  }

  Future<void> togglePrivacy() async {
    final next = !hideAmounts;
    await database.customStatement(
      'UPDATE vault_meta_table SET hide_amounts = ?',
      [next ? 1 : 0],
    );
    hideAmounts = next;
    notifyListeners();
  }

  Future<void> setHaptics(bool enabled) async {
    await database.customStatement(
      'UPDATE vault_meta_table SET haptics_enabled = ?',
      [enabled ? 1 : 0],
    );
    hapticsEnabled = enabled;
    notifyListeners();
  }

  Future<void> close() => database.close();
}
