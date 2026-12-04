import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/local_database.dart';
import '../domain/ledger_engine.dart';
import '../domain/money.dart';

typedef ReminderTap = ({String vault, String obligation, String? action});

abstract interface class ReminderDelivery {
  Future<bool> requestPermission();
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String body,
    required String payload,
    required bool sound,
  });
  Future<void> cancel(int id);
  Future<void> cancelAll();
}

abstract interface class BudgetNoticeDelivery {
  Future<void> budgetNotice({
    required int id,
    required String body,
    required String payload,
    required bool sound,
  });
}

class DeviceReminderDelivery implements ReminderDelivery, BudgetNoticeDelivery {
  DeviceReminderDelivery._();
  static final instance = DeviceReminderDelivery._();
  static final tapped = ValueNotifier<ReminderTap?>(null);
  final plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  Future<void> _initialize() async {
    final pending = _ready ??= _setup();
    try {
      await pending;
    } catch (_) {
      if (identical(_ready, pending)) _ready = null;
      rethrow;
    }
  }

  Future<void> prepare() => _initialize();
  void _route(String? payload, [String? action]) {
    try {
      final d = jsonDecode(payload ?? '') as Map<String, dynamic>;
      if (d['vault'] is String && d['obligation'] is String) {
        tapped.value = (
          vault: d['vault'] as String,
          obligation: d['obligation'] as String,
          action: action,
        );
      }
    } on FormatException {
      /* Ignore unrelated/malformed launch payloads. */
    } on TypeError {
      /* Ignore non-object payloads from older notifications. */
    }
  }

  Future<void> _setup() async {
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _route(response.payload, response.actionId),
    );
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      _route(
        launch?.notificationResponse?.payload,
        launch?.notificationResponse?.actionId,
      );
    }
  }

  @override
  Future<bool> requestPermission() async {
    await _initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: false, sound: true) ??
          false;
    }
    return false;
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String body,
    required String payload,
    required bool sound,
  }) async {
    await _initialize();
    await plugin.zonedSchedule(
      id: id,
      title: 'Hisaab',
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          sound ? 'hisaab_payments_sound_v1' : 'hisaab_payments_quiet_v1',
          'Payment reminders',
          channelDescription: 'Optional personal payment reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: sound,
          enableVibration: sound,
          visibility: NotificationVisibility.private,
          actions: const [
            AndroidNotificationAction(
              'snooze_hour',
              'In 1 hour',
              showsUserInterface: true,
              cancelNotification: false,
            ),
          ],
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: sound),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  @override
  Future<void> budgetNotice({
    required int id,
    required String body,
    required String payload,
    required bool sound,
  }) async {
    await _initialize();
    await plugin.show(
      id: id,
      title: 'Hisaab',
      body: body,
      payload: payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          sound ? 'hisaab_budgets_sound_v1' : 'hisaab_budgets_quiet_v1',
          'Budget alerts',
          channelDescription: 'Optional 80% and 100% budget alerts',
          playSound: sound,
          enableVibration: sound,
          visibility: NotificationVisibility.private,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: sound),
      ),
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _initialize();
    await plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    await _initialize();
    await plugin.cancelAll();
  }
}

/// Reminder intent is durable in encrypted SQLite; OS schedules are projections.
/// No notification action records a payment or changes an obligation balance.
class PaymentReminders {
  PaymentReminders({
    required this.db,
    required this.vaultId,
    required this.delivery,
  });
  final HisaabDatabase db;
  final String vaultId;
  final ReminderDelivery delivery;
  Future<void> _queue = Future.value();
  Future<void> _serial(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> set({
    required String obligationId,
    required DateTime at,
    required bool details,
    required LedgerState state,
  }) => _serial(() async {
    final ob = state.obligations[obligationId];
    if (ob == null || ob.isClosed) {
      throw StateError('Choose an outstanding payment.');
    }
    if (!at.isAfter(DateTime.now())) {
      throw ArgumentError('Choose a future reminder time.');
    }
    if (!await delivery.requestPermission()) {
      throw StateError(
        'Notifications are off. You can still use the due list.',
      );
    }
    final existing = await (db.select(
      db.remindersTable,
    )..where((t) => t.obligationId.equals(obligationId))).getSingleOrNull();
    final all = await db.select(db.remindersTable).get();
    final id =
        existing?.id ??
        ((all
                    .map((r) => int.parse(r.id))
                    .fold<int>(0, (a, b) => a > b ? a : b)) +
                1)
            .toString();
    // Persist intent first. Reopening reconciles an interrupted OS scheduling.
    await db
        .into(db.remindersTable)
        .insertOnConflictUpdate(
          RemindersTableCompanion.insert(
            id: id,
            obligationId: obligationId,
            remindAtIso: at.toUtc().toIso8601String(),
            enabled: const Value(true),
            showDetailsOnLockScreen: Value(details),
          ),
        );
    await _reconcile(state);
  });
  Future<void> disable(String obligationId) => _serial(() async {
    final row = await (db.select(
      db.remindersTable,
    )..where((t) => t.obligationId.equals(obligationId))).getSingleOrNull();
    if (row == null) return;
    await (db.update(db.remindersTable)..where((t) => t.id.equals(row.id)))
        .write(const RemindersTableCompanion(enabled: Value(false)));
    await delivery.cancel(int.parse(row.id));
  });
  Future<void> reconcile(LedgerState state) => _serial(() => _reconcile(state));
  Future<void> _reconcile(LedgerState state) async {
    final meta = await db.select(db.vaultMetaTable).getSingle();
    await _budgetNotices(state, meta.soundsEnabled);
    for (final row in await db.select(db.remindersTable).get()) {
      final id = int.parse(row.id), ob = state.obligations[row.obligationId];
      if (!row.enabled || ob == null || ob.isClosed) {
        await delivery.cancel(id);
        if (row.enabled) {
          await (db.update(db.remindersTable)
                ..where((t) => t.id.equals(row.id)))
              .write(const RemindersTableCompanion(enabled: Value(false)));
        }
        continue;
      }
      final at = DateTime.parse(row.remindAtIso);
      if (!at.isAfter(DateTime.now())) {
        await delivery.cancel(id);
        continue;
      }
      final person = state.people[ob.personId];
      final body = row.showDetailsOnLockScreen
          ? '${person?.name ?? ob.title} · ${MoneyCodec.format(ob.remainingMinor, spec: CurrencySpec.byCode(state.currencyCode))}'
          : 'Time to check an upcoming payment.';
      await delivery.schedule(
        id: id,
        at: at,
        body: body,
        payload: jsonEncode({'vault': vaultId, 'obligation': row.obligationId}),
        sound: meta.soundsEnabled,
      );
    }
  }

  Future<void> snooze(String obligationId, LedgerState state) =>
      _serial(() async {
        final row = await (db.select(
          db.remindersTable,
        )..where((t) => t.obligationId.equals(obligationId))).getSingleOrNull();
        if (row == null ||
            !row.enabled ||
            state.obligations[obligationId]?.isClosed != false) {
          return;
        }
        await (db.update(
          db.remindersTable,
        )..where((t) => t.id.equals(row.id))).write(
          RemindersTableCompanion(
            remindAtIso: Value(
              DateTime.now()
                  .add(const Duration(hours: 1))
                  .toUtc()
                  .toIso8601String(),
            ),
          ),
        );
        await _reconcile(state);
      });

  Future<void> _budgetNotices(LedgerState state, bool sound) async {
    final target = delivery;
    if (target is! BudgetNoticeDelivery ||
        await db.preference('budgetAlerts') != 'true') {
      return;
    }
    final now = DateTime.now();
    final month =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    for (final alert in await db.select(db.budgetAlertsSentTable).get()) {
      if (alert.monthKey != month ||
          await db.preference('delivered:${alert.dedupKey}') == 'true') {
        continue;
      }
      // Skip the lower warning when one mutation crossed both thresholds.
      final hundred = '${alert.categoryId}|$month|hundredPercent';
      if (alert.level == 'eightyPercent' &&
          state.sentBudgetAlertKeys.contains(hundred)) {
        continue;
      }
      final percent = alert.level == 'hundredPercent' ? '100%' : '80%';
      // Stable IDs replace an interrupted retry rather than creating another item.
      final id =
          100000 +
          alert.dedupKey.codeUnits.fold<int>(
            0,
            (v, c) => (v * 31 + c) % 1000000000,
          );
      await (target as BudgetNoticeDelivery).budgetNotice(
        id: id,
        body: 'A monthly budget has reached $percent. Open Hisaab to review.',
        payload: jsonEncode({'vault': vaultId, 'obligation': '__budget__'}),
        sound: sound,
      );
      await db.setPreference('delivered:${alert.dedupKey}', 'true');
    }
  }

  Future<void> close() => _serial(delivery.cancelAll);
  Future<void> drain() => _serial(() async {});
}
