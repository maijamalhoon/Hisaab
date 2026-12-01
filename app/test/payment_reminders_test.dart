import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/notifications/payment_reminders.dart';

class FakeDelivery implements ReminderDelivery {
  bool permission = true, fail = false;
  final scheduled = <int, ({String body, String payload, bool sound})>{};
  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String body,
    required String payload,
    required bool sound,
  }) async {
    if (fail) throw StateError('Synthetic OS failure');
    scheduled[id] = (body: body, payload: payload, sound: sound);
  }
}

void main() {
  late FinanceController c;
  late FakeDelivery delivery;
  late String bank;
  setUp(() async {
    delivery = FakeDelivery();
    c = await FinanceController.attach(
      HisaabDatabase(NativeDatabase.memory()),
      reminderDelivery: delivery,
    );
    await c.addAccount(
      'Bank',
      AccountKind.bank,
      BigInt.from(100000),
      FinanceController.today(),
    );
    bank = c.state.accounts.keys.single;
    await c.addBill(
      operationId: 'bill',
      title: 'Private bill',
      amount: BigInt.from(10000),
      date: FinanceController.today(),
    );
  });
  tearDown(() async {
    await c.close();
    c.dispose();
  });
  test('private defaults, partial refresh, snooze, sound and closed-payment cancellation', () async {
    final at = DateTime.now().add(const Duration(days: 1));
    await c.setReminder('bill_bill', at);
    expect(
      delivery.scheduled.values.single.body,
      'Time to check an upcoming payment.',
    );
    final id = delivery.scheduled.keys.single;
    await c.setReminder(
      'bill_bill',
      at.add(const Duration(minutes: 30)),
      details: true,
    );
    expect(delivery.scheduled.keys.single, id);
    expect(delivery.scheduled.values.single.body, contains('Private bill'));
    await c.payBill(
      operationId: 'half',
      billId: 'bill_bill',
      accountId: bank,
      amount: BigInt.from(4000),
      date: FinanceController.today(),
    );
    expect(delivery.scheduled.values.single.body, contains('Rs 60'));
    await c.setNotificationSound(false);
    expect(delivery.scheduled.values.single.sound, false);
    await c.payBill(
      operationId: 'rest',
      billId: 'bill_bill',
      accountId: bank,
      amount: BigInt.from(6000),
      date: FinanceController.today(),
    );
    expect(delivery.scheduled, isEmpty);
    expect(
      (await c.database.select(c.database.remindersTable).get()).single.enabled,
      false,
    );
    expect(c.state.accounts[bank]!.balanceMinor, BigInt.from(90000));
  });
  test('denied permission and past dates do not create reminder or money movements', () async {
    delivery.permission = false;
    await expectLater(
      c.setReminder('bill_bill', DateTime.now().add(const Duration(days: 1))),
      throwsStateError,
    );
    await expectLater(
      c.setReminder(
        'bill_bill',
        DateTime.now().subtract(const Duration(minutes: 1)),
      ),
      throwsArgumentError,
    );
    expect(await c.database.select(c.database.remindersTable).get(), isEmpty);
    expect(c.state.accounts[bank]!.balanceMinor, BigInt.from(100000));
    expect(c.state.entries, hasLength(2));
  });
  test('interrupted schedule preserves durable intent; notification failure never rolls back a payment', () async {
    delivery.fail = true;
    await expectLater(
      c.setReminder('bill_bill', DateTime.now().add(const Duration(days: 1))),
      throwsStateError,
    );
    expect(
      await c.database.select(c.database.remindersTable).get(),
      hasLength(1),
    );
    await c.payBill(
      operationId: 'half',
      billId: 'bill_bill',
      accountId: bank,
      amount: BigInt.from(4000),
      date: FinanceController.today(),
    );
    expect(c.reminderWarning, isNotNull);
    expect(c.state.accounts[bank]!.balanceMinor, BigInt.from(96000));
    delivery.fail = false;
    await c.reminders!.reconcile(c.state);
    expect(delivery.scheduled, hasLength(1));
    await c.pauseReminders();
    expect(delivery.scheduled, isEmpty);
    expect(
      (await c.database.select(c.database.remindersTable).get()).single.enabled,
      true,
    );
  });
}
