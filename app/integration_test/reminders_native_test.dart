import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:hisaab/notifications/payment_reminders.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native private reminder scheduling and cancellation', (
    tester,
  ) async {
    final delivery = DeviceReminderDelivery.instance;
    await delivery.prepare();
    final granted = await delivery.requestPermission();
    expect(
      granted,
      isTrue,
      reason: 'Notification permission must be allowed on this physical phone to verify delivery.',
    );
    const id = 2147483000;
    try {
      await delivery.schedule(
        id: id,
        at: DateTime.now().add(const Duration(hours: 1)),
        body: 'Time to check an upcoming payment.',
        payload: '{"vault":"synthetic-native-test","obligation":"synthetic"}',
        sound: false,
      );
      final pending = await delivery.plugin.pendingNotificationRequests();
      final row = pending.singleWhere((p) => p.id == id);
      expect(row.title, 'Hisaab');
      expect(row.body, 'Time to check an upcoming payment.');
      await delivery.plugin.show(
        id: id,
        title: 'Hisaab test',
        body: 'Private notification test. No payment was recorded.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'hisaab_test_quiet_v1',
            'Hisaab test',
            playSound: false,
            enableVibration: false,
            visibility: NotificationVisibility.private,
          ),
        ),
      );
      final active = await delivery.plugin.getActiveNotifications();
      expect(active.any((n) => n.id == id), isTrue);
      await delivery.cancel(id);
      expect(
        (await delivery.plugin.pendingNotificationRequests()).any(
          (n) => n.id == id,
        ),
        isFalse,
      );
      // ignore: avoid_print
      print(
        'HISAAB_REMINDER_NATIVE_PASS: permission, generic private body, pending schedule, active notification, cancellation',
      );
    } finally {
      await delivery.cancel(id);
    }
  });
}
