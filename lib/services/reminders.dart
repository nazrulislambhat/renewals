import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color, DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/billing.dart';
import '../core/money.dart';
import '../core/things.dart';
import '../ui/badge.dart' show drawLogo;
import 'answers.dart';
import 'phone.dart';
import 'reminder_style.dart';

const _keep = 'keep';
const _cancel = 'cancel';
const _paid = 'paid';
const _tomorrow = 'tomorrow';

/// A reminder that was tapped, or whose Cancel was pressed.
typedef Opened = ({String sub, bool cancel});

/// Schedules reminders with Android itself, so they arrive offline, with the
/// app closed, and after a restart.
class Reminders extends ChangeNotifier {
  Reminders([this._prefs])
    : style = _prefs == null
          ? const ReminderStyle()
          : ReminderStyle.read(_prefs);

  final SharedPreferences? _prefs;
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();
  (List<Subscription>, Currency)? _last;

  /// Whether Android lets the app notify, and on the minute.
  bool allowed = true;
  bool exact = true;
  ReminderStyle style;

  /// The reminder that opened the app, until a screen takes it.
  final opened = ValueNotifier<Opened?>(null);

  void _open(NotificationResponse r) {
    final j = _payload(r);
    if (j == null) return;
    opened.value = (sub: j['sub'] as String, cancel: r.actionId == _cancel);
  }

  /// Reminders will really arrive.
  bool get active => allowed && style.on;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    if (kIsWeb) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_renewal'),
      ),
      onDidReceiveNotificationResponse: _open,
      onDidReceiveBackgroundNotificationResponse: answerReminder,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      if (launch?.notificationResponse case final r?) _open(r);
    }
    await refreshStatus();
    await _tidyChannels();
  }

  Future<void> refreshStatus() async {
    if (kIsWeb) return;
    allowed = await _android?.areNotificationsEnabled() ?? true;
    exact = await _android?.canScheduleExactNotifications() ?? true;
    notifyListeners();
  }

  Future<bool> askPermission() async {
    await _android?.requestNotificationsPermission();
    await refreshStatus();
    return allowed;
  }

  /// Asks to notify, if it is needed. Call it when something with a reminder has
  /// just been added, so the reason is obvious.
  Future<void> askIfNeeded() async {
    try {
      await refreshStatus();
      if (!allowed && style.on) await askPermission();
    } catch (e) {
      // Never lose an item because the question couldn't be asked.
      debugPrint('Could not check notifications: $e');
    }
  }

  /// Opens the system screen for "Alarms & reminders".
  Future<void> askExact() async {
    await _android?.requestExactAlarmsPermission();
    await refreshStatus();
  }

  /// The switch in Settings. Android asks its question only once or twice, so
  /// after that the way back is through its own settings.
  Future<void> turn(bool on) async {
    await setStyle(style.copyWith(on: on));
    if (on && !allowed && !await askPermission()) await Phone.openSettings();
  }

  Future<void> setStyle(ReminderStyle next) async {
    final newChannel = next.channel != style.channel;
    style = next;
    notifyListeners();
    final prefs = _prefs;
    if (prefs != null) await next.write(prefs);
    // Waiting reminders carry their look with them, so make them again.
    if (_last case (final items, final currency)) {
      await reschedule(items, currency);
    }
    if (newChannel) await _tidyChannels();
  }

  /// Leaves one entry in Android's settings: the sound in use.
  Future<void> _tidyChannels() async {
    if (kIsWeb) return;
    try {
      final android = _android;
      if (android == null) return;
      await android.createNotificationChannel(_channelOf(style));
      for (final c
          in await android.getNotificationChannels() ??
              const <AndroidNotificationChannel>[]) {
        if (c.id != style.channel) {
          await android.deleteNotificationChannel(channelId: c.id);
        }
      }
    } catch (e) {
      debugPrint('Could not tidy the notification channels: $e');
    }
  }

  /// Shows a real-looking reminder now, or after [wait] so that there is time
  /// to lock the phone.
  Future<void> test({Duration wait = Duration.zero}) async {
    final now = DateTime.now();
    final (items, currency) = _last ?? (const <Subscription>[], Currency.inr);
    final sub = planReminders(items, now, limit: 1).firstOrNull?.renewal.sub;
    final (title, body) = reminderText(
      name: sub?.name ?? 'Netflix',
      kind: sub?.ask == Ask.pay ? Reminding.pay : Reminding.keep,
      date: dateOnly(now).add(const Duration(days: 2)),
      shownOn: now,
      price: _price(sub?.amountMinor ?? 64900, currency),
    );
    final logo = await _logoFile(sub?.name ?? 'Netflix', sub);
    await Future<void>.delayed(wait);
    await _plugin.show(
      id: 999999,
      title: title,
      body: body,
      notificationDetails: _details(style, logo: logo, note: 'Test'),
    );
  }

  String _price(int minor, Currency currency) =>
      minor > 0 && !style.hidePrices ? currency.format(minor) : '';

  /// Replaces everything pending. Calls queue up so two can't interleave.
  Future<void> reschedule(List<Subscription> items, Currency currency) {
    _last = (items, currency);
    if (kIsWeb) return _queue; // The phone sets off reminders.
    return _queue = _queue.then((_) => _reschedule(items, currency)).catchError(
      (Object e) {
        debugPrint('Could not schedule reminders: $e');
      },
    );
  }

  Future<void> _reschedule(List<Subscription> items, Currency currency) async {
    final canBeExact = await _android?.canScheduleExactNotifications() ?? false;

    await _plugin.cancelAllPendingNotifications();
    if (!style.on) return;
    final logos = <String, String?>{};
    var id = 1;
    for (final p in planReminders(items, DateTime.now())) {
      final s = p.renewal.sub;
      final price = _price(s.amountMinor, currency);
      final (title, body) = reminderText(
        name: s.name,
        kind: p.kind,
        date: p.renewal.date,
        shownOn: p.fireAt,
        price: price,
      );
      final logo = logos[s.id] ??= await _logoFile(s.name, s);
      await _schedule(
        _plugin,
        id: id++,
        title: title,
        body: body,
        at: p.fireAt,
        exact: canBeExact,
        details: _details(style, logo: logo, kind: p.kind),
        payload: jsonEncode({
          'sub': s.id,
          'name': s.name,
          'kind': p.kind.name,
          'price': price,
          'date': isoDate(p.renewal.date),
          'minute': s.minuteOfDay,
          'logo': logo,
        }),
      );
    }
    await _dropOldLogos(items);
  }

  String? _logoDir;

  /// Android reads the picture from a file when the reminder appears.
  Future<String?> _logoFile(String name, Subscription? s) async {
    try {
      final dir = _logoDir ??= await Phone.filesDir();
      if (dir == null) return null;
      final color = s?.color ?? neutralTile;
      final id = s?.id ?? 'example';
      final file = File(
        '$dir/logos/${id}_${_print('$name|$color|${s?.logo}')}.png',
      );
      if (!file.existsSync()) {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(await drawLogo(name, s?.logo ?? '', color));
      }
      return file.path;
    } catch (e) {
      // A reminder without its picture is still a reminder.
      debugPrint('No logo for a reminder: $e');
      return null;
    }
  }

  Future<void> _dropOldLogos(List<Subscription> items) async {
    final dir = Directory('$_logoDir/logos');
    if (_logoDir == null || !dir.existsSync()) return;
    final wanted = {
      for (final s in items)
        '${s.id}_${_print('${s.name}|${s.color}|${s.logo}')}.png',
    };
    for (final f in dir.listSync()) {
      if (!wanted.contains(f.uri.pathSegments.last)) await f.delete();
    }
  }

  /// A short fingerprint (FNV-1a), so a changed logo gets a new file.
  static String _print(String text) {
    var h = 0x811c9dc5;
    for (final u in text.codeUnits) {
      h = ((h ^ u) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16);
  }
}

/// Now on this phone's clock, in the same form as [PlannedReminder.fireAt].
DateTime _wallNow() {
  final n = DateTime.now();
  return DateTime.utc(n.year, n.month, n.day, n.hour, n.minute, n.second);
}

AndroidNotificationSound? _soundOf(Tone t) => switch (t.file) {
  final file? => RawResourceAndroidNotificationSound(file),
  null => null,
};

AndroidNotificationChannel _channelOf(ReminderStyle s) =>
    AndroidNotificationChannel(
      s.channel,
      'Renewal reminders',
      description: 'Before something renews or is due. Sound: ${s.tone.label}',
      importance: Importance.high,
      playSound: s.tone != Tone.silent,
      sound: _soundOf(s.tone),
      enableVibration: s.vibrate,
    );

NotificationDetails _details(
  ReminderStyle s, {
  String? logo,
  Reminding? kind,
  String? note,
}) {
  final channel = _channelOf(s);
  return NotificationDetails(
    android: AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.description,
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      color: const Color(0xFFC81E25),
      playSound: channel.playSound,
      sound: channel.sound,
      enableVibration: s.vibrate,
      largeIcon: logo == null ? null : FilePathAndroidBitmap(logo),
      subText: note,
      visibility: s.lockScreen
          ? NotificationVisibility.public
          : NotificationVisibility.secret,
      actions: switch (kind) {
        Reminding.keep => const [
          // Cancelling takes a message to send, so that one opens the app.
          AndroidNotificationAction(
            _cancel,
            'Cancel',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(_keep, 'Keep'),
        ],
        Reminding.pay => const [
          AndroidNotificationAction(_tomorrow, 'Remind me tomorrow'),
          AndroidNotificationAction(_paid, 'Paid'),
        ],
        _ => null,
      },
    ),
  );
}

Future<void> _schedule(
  FlutterLocalNotificationsPlugin plugin, {
  required int id,
  required String title,
  required String body,
  required DateTime at,
  required bool exact,
  required NotificationDetails details,
  String? payload,
}) => plugin.zonedSchedule(
  id: id,
  title: title,
  body: body,
  // Local wall-clock time turned into an exact instant. Phones report zone
  // names the tz database may not know (Asia/Calcutta), so avoid names.
  // Reminders are rebuilt on resume, which covers changing time zone.
  scheduledDate: tz.TZDateTime.from(
    DateTime(at.year, at.month, at.day, at.hour, at.minute),
    tz.UTC,
  ),
  notificationDetails: details,
  payload: payload,
  androidScheduleMode: exact
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle,
);

Map<String, dynamic>? _payload(NotificationResponse r) {
  try {
    return jsonDecode(r.payload ?? '') as Map<String, dynamic>;
  } catch (_) {
    return null; // The test reminder carries nothing.
  }
}

/// Keep, Paid and "Remind me tomorrow" on a notification. Android runs this on
/// its own, with the app closed, so it can only use what the reminder carried.
@pragma('vm:entry-point')
Future<void> answerReminder(NotificationResponse r) async {
  final j = _payload(r);
  if (j == null) return;
  final decision = switch (r.actionId) {
    _keep => Decision.keep,
    _paid => Decision.paid,
    _tomorrow => Decision.later,
    _ => null,
  };
  if (decision == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final sub = j['sub'] as String;
  final date = dateOnly(DateTime.parse(j['date'] as String));
  final now = _wallNow();
  final tomorrow = dateOnly(now).add(const Duration(days: 1));
  await Answers.add(
    Answer(sub, decision, date, decision == Decision.later ? tomorrow : null),
  );

  // The rest is worked out again when the app opens. Until then, make sure the
  // phone does what was asked.
  final plugin = FlutterLocalNotificationsPlugin();
  for (final p in await plugin.pendingNotificationRequests()) {
    final other = _payload(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: p.payload,
      ),
    );
    if (other?['sub'] == sub && other?['date'] == j['date']) {
      await plugin.cancel(id: p.id);
    }
  }
  if (decision != Decision.later) return;
  final kind = Reminding.values.byName(j['kind'] as String);
  final at = tomorrow.add(Duration(minutes: j['minute'] as int));
  final (title, body) = reminderText(
    name: j['name'] as String,
    kind: kind,
    date: date,
    shownOn: at,
    price: j['price'] as String,
  );
  final android = plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await _schedule(
    plugin,
    // Clear of the numbers used for ordinary ones.
    id: 100000 + int.parse(Reminders._print(sub), radix: 16) % 100000,
    title: title,
    body: body,
    at: at,
    exact: await android?.canScheduleExactNotifications() ?? false,
    details: _details(
      ReminderStyle.read(await SharedPreferences.getInstance()),
      logo: j['logo'] as String?,
      kind: kind,
    ),
    payload: r.payload,
  );
}
