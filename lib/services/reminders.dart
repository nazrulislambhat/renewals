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
import '../ui/badge.dart' show drawLogo;
import 'phone.dart';
import 'reminder_style.dart';

const _tomorrow = 'tomorrow';
const _snoozedKey = 'snoozed_reminders';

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
      onDidReceiveBackgroundNotificationResponse: remindTomorrow,
    );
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
    final next = planReminders(items, now, limit: 1).firstOrNull;
    final sub = next?.renewal.sub;
    final date = dateOnly(now).add(const Duration(days: 2));
    final (title, body) = reminderText(
      name: sub?.name ?? 'Netflix',
      once: sub?.cycle == BillingCycle.once,
      due: dueIn(2880),
      date: date,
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
    Future<String?> logoOf(Subscription s) async =>
        logos[s.id] ??= await _logoFile(s.name, s);

    var id = 1;
    for (final p in planReminders(items, DateTime.now())) {
      final s = p.renewal.sub;
      final price = _price(s.amountMinor, currency);
      final (title, body) = reminderText(
        name: s.name,
        once: s.cycle == BillingCycle.once,
        due: dueIn(p.minutesBefore),
        date: p.renewal.date,
        shownOn: p.fireAt,
        price: price,
      );
      final logo = await logoOf(s);
      await _schedule(
        _plugin,
        id: id++,
        title: title,
        body: body,
        at: p.fireAt,
        exact: canBeExact,
        details: _details(
          style,
          logo: logo,
          // Tomorrow has to come before the renewal does.
          canWait: p.minutesBefore >= 1440,
        ),
        payload: jsonEncode({
          'sub': s.id,
          'name': s.name,
          'once': s.cycle == BillingCycle.once,
          'price': price,
          'date': isoDate(p.renewal.date),
          'minute': p.fireAt.hour * 60 + p.fireAt.minute,
          'logo': logo,
        }),
      );
    }
    await _scheduleSnoozed(items, currency, canBeExact, logoOf);
    await _dropOldLogos(items);
  }

  /// Puts back the ones someone asked to see again, which were just cancelled
  /// with the rest. Dropped if the item is gone or its date has moved.
  Future<void> _scheduleSnoozed(
    List<Subscription> items,
    Currency currency,
    bool exact,
    Future<String?> Function(Subscription) logoOf,
  ) async {
    final saved = SharedPreferencesAsync();
    final waiting = await saved.getStringList(_snoozedKey) ?? const <String>[];
    if (waiting.isEmpty) return;
    final keep = <String>[];
    for (final raw in waiting) {
      final z = _Snoozed.parse(raw);
      final s = items.where((x) => x.id == z?.sub).firstOrNull;
      if (z == null || s == null || !z.at.isAfter(_wallNow())) continue;
      if (s.nextOnOrAfter(z.date) != z.date) continue;
      keep.add(raw);
      await z.schedule(
        _plugin,
        style,
        name: s.name,
        once: s.cycle == BillingCycle.once,
        price: _price(s.amountMinor, currency),
        logo: await logoOf(s),
        exact: exact,
      );
    }
    if (keep.length != waiting.length) {
      await saved.setStringList(_snoozedKey, keep);
    }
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
  bool canWait = false,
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
      actions: [
        if (canWait)
          const AndroidNotificationAction(_tomorrow, 'Remind me tomorrow'),
      ],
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

/// A reminder someone asked to see again the next day.
class _Snoozed {
  const _Snoozed(this.sub, this.date, this.at);
  final String sub;
  final DateTime date;
  final DateTime at;

  static _Snoozed? parse(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return _Snoozed(
        j['sub'] as String,
        dateOnly(DateTime.parse(j['date'] as String)),
        DateTime.parse(j['at'] as String),
      );
    } catch (e) {
      debugPrint('Skipping an unreadable reminder: $e');
      return null;
    }
  }

  String toJson() => jsonEncode({
    'sub': sub,
    'date': isoDate(date),
    'at': at.toIso8601String(),
  });

  Future<void> schedule(
    FlutterLocalNotificationsPlugin plugin,
    ReminderStyle style, {
    required String name,
    required bool once,
    required String price,
    required String? logo,
    required bool exact,
  }) {
    final days = date.difference(dateOnly(at)).inDays;
    final (title, body) = reminderText(
      name: name,
      once: once,
      due: days <= 0 ? 'today' : dueIn(days * 1440),
      date: date,
      shownOn: at,
      price: price,
    );
    return _schedule(
      plugin,
      // Clear of the numbers used for ordinary ones.
      id: 100000 + int.parse(Reminders._print(sub), radix: 16) % 100000,
      title: title,
      body: body,
      at: at,
      exact: exact,
      details: _details(style, logo: logo, canWait: days >= 1),
      payload: jsonEncode({
        'sub': sub,
        'name': name,
        'once': once,
        'price': price,
        'date': isoDate(date),
        'minute': at.hour * 60 + at.minute,
        'logo': logo,
      }),
    );
  }
}

/// "Remind me tomorrow" on a notification. Android runs this on its own, with
/// the app closed, so it can only use what the reminder carried.
@pragma('vm:entry-point')
Future<void> remindTomorrow(NotificationResponse r) async {
  final payload = r.payload;
  if (r.actionId != _tomorrow || payload == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final j = jsonDecode(payload) as Map<String, dynamic>;
  final now = _wallNow();
  final z = _Snoozed(
    j['sub'] as String,
    dateOnly(DateTime.parse(j['date'] as String)),
    dateOnly(now).add(Duration(days: 1, minutes: j['minute'] as int)),
  );
  final plugin = FlutterLocalNotificationsPlugin();
  final android = plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await z.schedule(
    plugin,
    ReminderStyle.read(await SharedPreferences.getInstance()),
    name: j['name'] as String,
    once: j['once'] as bool,
    price: j['price'] as String,
    logo: j['logo'] as String?,
    exact: await android?.canScheduleExactNotifications() ?? false,
  );
  // Remembered too, because opening the app rebuilds every reminder.
  final saved = SharedPreferencesAsync();
  await saved.setStringList(_snoozedKey, [
    for (final raw
        in await saved.getStringList(_snoozedKey) ?? const <String>[])
      if (_Snoozed.parse(raw)?.sub != z.sub) raw,
    z.toJson(),
  ]);
}
