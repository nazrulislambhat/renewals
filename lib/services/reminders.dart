import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/billing.dart';
import '../core/dates.dart';
import '../core/money.dart';

/// Schedules reminders with Android itself, so they arrive offline, with the
/// app closed, and after a restart.
class Reminders extends ChangeNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();

  bool allowed = true;
  bool exact = true;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_renewal'),
      ),
    );
    await refreshStatus();
  }

  Future<void> refreshStatus() async {
    allowed = await _android?.areNotificationsEnabled() ?? true;
    exact = await _android?.canScheduleExactNotifications() ?? true;
    notifyListeners();
  }

  Future<bool> askPermission() async {
    await _android?.requestNotificationsPermission();
    await refreshStatus();
    return allowed;
  }

  /// Opens the system screen for "Alarms & reminders".
  Future<void> askExact() async {
    await _android?.requestExactAlarmsPermission();
    await refreshStatus();
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'renewals',
      'Renewal reminders',
      channelDescription: 'Reminders before something renews or is due',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      color: Color(0xFFC81E25),
    ),
  );

  Future<void> test() => _plugin.show(
    id: 999999,
    title: 'Reminders are working',
    body: 'This is how a renewal reminder will look.',
    notificationDetails: _details,
  );

  /// Replaces everything pending. Calls queue up so two can't interleave.
  Future<void> reschedule(List<Subscription> items, Currency currency) =>
      _queue = _queue.then((_) => _reschedule(items, currency)).catchError((
        Object e,
      ) {
        debugPrint('Could not schedule reminders: $e');
      });

  Future<void> _reschedule(List<Subscription> items, Currency currency) async {
    final canBeExact = await _android?.canScheduleExactNotifications() ?? false;

    await _plugin.cancelAllPendingNotifications();
    var id = 1;
    for (final p in planReminders(items, DateTime.now())) {
      final s = p.renewal.sub;
      final f = p.fireAt;
      final price = s.amountMinor > 0
          ? '${currency.format(s.amountMinor)} · '
          : '';
      final verb = s.cycle == BillingCycle.once ? 'is due' : 'renews';
      await _plugin.zonedSchedule(
        id: id++,
        title: '${s.name} $verb ${dueIn(p.minutesBefore)}',
        body: '$price${fullDate(p.renewal.date)}',
        // Local wall-clock time turned into an exact instant. Phones report zone
        // names the tz database may not know (Asia/Calcutta), so avoid names.
        // Reminders are rebuilt on resume, which covers changing time zone.
        scheduledDate: tz.TZDateTime.from(
          DateTime(f.year, f.month, f.day, f.hour, f.minute),
          tz.UTC,
        ),
        notificationDetails: _details,
        androidScheduleMode: canBeExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
