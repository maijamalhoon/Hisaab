import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/local_database.dart';
import '../data/portable_backup.dart';
import '../domain/ledger_engine.dart';
import '../domain/models.dart';
import '../notifications/payment_reminders.dart';

enum MovementKind { expense, income, lend, borrow, receive, repay, transfer }

/// One encrypted financial space, isolated by identity. Cloud sync is gated.
class FinanceController extends ChangeNotifier {
  FinanceController._(
    this.database,
    this.state, {
    required this.isDemo,
    required this.activeVaultId,
    required this.activeOwnerId,
  });

  final HisaabDatabase database;
  final bool isDemo;
  final String activeVaultId;
  final String activeOwnerId;
  LedgerState state;
  bool saving = false;
  bool hideAmounts = false;
  bool hapticsEnabled = true;
  String themePreference = 'system';
  bool soundsEnabled = true;
  String? reminderWarning;
  PaymentReminders? reminders;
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

  static Future<FinanceController> openDevice({
    String? authenticatedOwnerId,
  }) async {
    if (authenticatedOwnerId != null &&
        !RegExp(r'^[a-fA-F0-9-]{36}$').hasMatch(authenticatedOwnerId)) {
      throw ArgumentError('A verified user ID is required.');
    }
    final localVault = authenticatedOwnerId == null
        ? vaultId
        : 'user-$authenticatedOwnerId-v1';
    final keyName = authenticatedOwnerId == null
        ? 'hisaab.alpha.v1.database-key'
        : 'hisaab.user.$authenticatedOwnerId.v1.database-key';
    final folder = await getApplicationSupportDirectory();
    final file = File(p.join(folder.path, '$localVault.sqlite'));
    const store = FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
    );
    var key = await store.read(key: keyName);
    if (key == null) {
      if (await file.exists()) {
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
      );
      final delivery = DeviceReminderDelivery.instance;
      controller.reminders = PaymentReminders(
        db: db,
        vaultId: controller.activeVaultId,
        delivery: delivery,
      );
      try {
        await delivery.prepare();
        await controller.reminders!.reconcile(controller.state);
      } catch (_) {
        controller.reminderWarning =
            'Reminders need attention. Your financial records are saved.';
      }
      return controller;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  static Future<FinanceController> attach(
    HisaabDatabase db, {
    bool isDemo = false,
    String vaultIdentity = vaultId,
    String ownerIdentity = ownerId,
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
    );
    final meta = await db.select(db.vaultMetaTable).getSingle();
    result.hideAmounts = meta.hideAmounts;
    result.hapticsEnabled = meta.hapticsEnabled;
    result.soundsEnabled = meta.soundsEnabled;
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
        vaultId: activeVaultId,
        opId: id,
        commandKind: kind,
        payload: payload,
        apply: (current) => transform(current, id),
      );
      state = result.state;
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

  Future<String> addPerson(
    String name,
    String relationship, {
    String? operationId,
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
      avatarColorHex: colors[seed % colors.length],
      avatarSeed: seed,
    );
    await _apply(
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
        'dueDate': dueDate,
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
            dueDate: dueDate,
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

  Future<void> addOpeningDebt({
    required String operationId,
    required String personId,
    required ObligationDirection direction,
    required BigInt amount,
    required String date,
    String? dueDate,
    String note = '',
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
    (s, op) => s.addOpeningObligation(
      obligationId: 'ob_$op',
      opId: op,
      personId: personId,
      direction: direction,
      amountMinor: amount,
      createdDate: date,
      dueDate: dueDate,
      title: note,
    ),
    operationId: operationId,
  );

  Future<void> addBill({
    required String operationId,
    required String title,
    required BigInt amount,
    required String date,
    String? dueDate,
    String? categoryId,
  }) => _apply(
    'create_bill',
    {
      'title': title,
      'amountMinor': amount.toString(),
      'date': date,
      'dueDate': dueDate,
      'categoryId': categoryId,
    },
    (s, op) => s.createBill(
      opId: op,
      billId: 'bill_$op',
      title: title,
      amountMinor: amount,
      createdDate: date,
      dueDate: dueDate,
      defaultCategoryId: categoryId,
    ),
    operationId: operationId,
  );

  Future<void> payBill({
    required String operationId,
    required String billId,
    required String accountId,
    required BigInt amount,
    required String date,
  }) => _apply(
    'pay_bill',
    {
      'billId': billId,
      'accountId': accountId,
      'amountMinor': amount.toString(),
      'date': date,
    },
    (s, op) => s.payBill(
      opId: op,
      billId: billId,
      accountId: accountId,
      amountMinor: amount,
      effectiveDate: date,
    ),
    operationId: operationId,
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

  Future<void> setBudget({
    required String operationId,
    required String categoryId,
    required String month,
    required BigInt limit,
    required bool futureMonths,
  }) => _apply(
    'set_budget',
    {
      'categoryId': categoryId,
      'month': month,
      'limitMinor': limit.toString(),
      'futureMonths': futureMonths,
    },
    (s, op) => LedgerApplyResult(
      state: s.setBudgetLimit(
        ruleId: 'budget_$op',
        categoryId: categoryId,
        effectiveMonth: month,
        limitMinor: limit,
        applyToFutureMonths: futureMonths,
      ),
    ),
    operationId: operationId,
  );

  Future<void> addCategory({
    required String operationId,
    required String name,
  }) => _apply('create_category', {'name': name.trim()}, (s, op) {
    if (name.trim().isEmpty || name.trim().length > 40) {
      throw const DomainValidationException(
        'invalid_category_name',
        'Use a category name of 1 to 40 characters.',
      );
    }
    if (s.categories.values.any(
      (c) => c.name.toLowerCase() == name.trim().toLowerCase(),
    )) {
      throw const DomainValidationException(
        'duplicate_category_name',
        'This category already exists.',
      );
    }
    return LedgerApplyResult(
      state: s.upsertCategory(
        SpendingCategory(
          id: 'cat_$op',
          name: name.trim(),
          iconKey: 'category',
          colorHex: '#7050E8',
        ),
      ),
    );
  }, operationId: operationId);

  Future<void> updateInvestment({
    required String operationId,
    required String accountId,
    required BigInt value,
    required String date,
    String note = '',
  }) => _apply(
    'investment_valuation',
    {
      'accountId': accountId,
      'valueMinor': value.toString(),
      'date': date,
      'note': note,
    },
    (s, op) => s.recordInvestmentValuation(
      opId: op,
      accountId: accountId,
      newTotalValueMinor: value,
      effectiveDate: date,
      note: note,
    ),
    operationId: operationId,
  );

  Future<void> correctBalance({
    required String operationId,
    required String accountId,
    required BigInt value,
    required String date,
    required String explanation,
  }) => _apply(
    'balance_correction',
    {
      'accountId': accountId,
      'valueMinor': value.toString(),
      'date': date,
      'explanation': explanation,
    },
    (s, op) => s.correctAccountBalance(
      opId: op,
      accountId: accountId,
      targetBalanceMinor: value,
      effectiveDate: date,
      explanation: explanation,
    ),
    operationId: operationId,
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

  PortableBackup get portableBackup =>
      PortableBackup(database, vaultId: activeVaultId, ownerId: activeOwnerId);

  Future<void> restoreBackup(BackupPreview preview) async {
    if (isDemo || saving) throw StateError('Finish the current save first.');
    saving = true;
    notifyListeners();
    try {
      final restored = await database.transaction(() async {
        final ledger = await portableBackup.restore(preview);
        final meta = await database.select(database.vaultMetaTable).getSingle();
        return (ledger, meta);
      });
      state = restored.$1;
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

  Future<void> close() async {
    await reminders?.drain();
    await database.close();
  }
}
