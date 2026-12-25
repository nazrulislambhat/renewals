// Pure Dart: no Flutter imports, so this logic is testable on its own.
//
// Calendar dates are DateTime.utc(y, m, d). Using UTC for date-only maths means
// adding a day can never be thrown off by a daylight-saving change.

import 'dates.dart';
import 'things.dart';

/// The plain tile for items without a logo. Follows light and dark mode.
const neutralTile = 0xFFE5E7EB;

DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

enum BillingCycle {
  once('One time'),
  weekly('Weekly'),
  monthly('Monthly'),
  quarterly('Every 3 months'),
  yearly('Yearly');

  const BillingCycle(this.label);
  final String label;

  static BillingCycle parse(String? name) => values.firstWhere(
    (c) => c.name == name,
    orElse: () => BillingCycle.monthly,
  );
}

/// What a new item reminds you with, unless you choose otherwise. A yearly
/// charge is easy to forget and costs more, so it gets a week's notice too.
List<int> usualReminders(BillingCycle c) =>
    c == BillingCycle.yearly ? const [10080, 1440] : const [1440];

/// What TickPocket asks before a payment: is it still worth it, or is it paid?
enum Ask { keep, pay }

/// The answer someone gave. [Subscription.decidedOn] says for which payment, and
/// [Subscription.askOn] when to ask again.
enum Decision {
  none,

  keep,
  paid,

  /// Not yet; the payment stays open, even past its date.
  later,

  /// Asked them to cancel, but not confirmed yet.
  cancelling,

  /// Cancelled, so the payment on decidedOn should never be taken.
  cancelled;

  static Decision parse(String? name) => values.asNameMap()[name] ?? none;
}

class YearMonth {
  const YearMonth(this.year, this.month);
  factory YearMonth.of(DateTime d) => YearMonth(d.year, d.month);

  final int year;
  final int month;

  YearMonth plus(int months) {
    final d = DateTime.utc(year, month + months);
    return YearMonth(d.year, d.month);
  }

  DateTime get first => DateTime.utc(year, month);
  DateTime get last => DateTime.utc(year, month, daysInMonth(year, month));

  int compareTo(YearMonth o) => (year * 12 + month) - (o.year * 12 + o.month);

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    required this.amountMinor,
    required this.cycle,
    required this.anchor,
    required this.color,
    this.reminders = const [1440],
    this.minuteOfDay = 9 * 60,
    this.note = '',
    this.logo = '',
    this.askChoice,
    this.decision = Decision.none,
    this.decidedOn,
    this.askOn,
    this.editedAt,
  });

  final String id;
  final String name;

  /// Price in the smallest unit (paise, cents), so totals never drift.
  final int amountMinor;
  final BillingCycle cycle;

  /// First renewal date. Nothing is shown before it.
  final DateTime anchor;
  final int color;

  /// Minutes before the renewal at which to notify. 0 means at the time.
  final List<int> reminders;

  /// Local time of day the renewal is counted from, in minutes after midnight.
  final int minuteOfDay;
  final String note;

  /// See LogoRef in services/logos.dart. Empty means automatic.
  final String logo;

  /// Null means worked out from the name.
  final Ask? askChoice;
  final Decision decision;
  final DateTime? decidedOn;
  final DateTime? askOn;

  bool get cancelled => decision == Decision.cancelled;

  /// When the person last changed it, on any phone. The newest edit wins.
  final DateTime? editedAt;

  int get _stepMonths => switch (cycle) {
    BillingCycle.monthly => 1,
    BillingCycle.quarterly => 3,
    BillingCycle.yearly => 12,
    _ => 0,
  };

  /// The [n]th renewal. Always measured from the anchor, so a plan that renews
  /// on the 31st uses 28 Feb and then returns to 31 Mar.
  DateTime _occurrence(int n) {
    switch (cycle) {
      case BillingCycle.once:
        return anchor;
      case BillingCycle.weekly:
        return anchor.add(Duration(days: 7 * n));
      case BillingCycle.monthly:
      case BillingCycle.quarterly:
      case BillingCycle.yearly:
        final m = DateTime.utc(anchor.year, anchor.month + _stepMonths * n);
        final last = daysInMonth(m.year, m.month);
        return DateTime.utc(
          m.year,
          m.month,
          anchor.day > last ? last : anchor.day,
        );
    }
  }

  /// Renewals between [from] and [to], both inclusive. None once cancelled.
  List<DateTime> occurrences(DateTime from, DateTime to) {
    if (cancelled) {
      if (decidedOn case final end? when !to.isBefore(end)) {
        to = end.subtract(const Duration(days: 1));
      }
      if (to.isBefore(from)) return [];
    }
    if (cycle == BillingCycle.once) {
      return anchor.isBefore(from) || anchor.isAfter(to) ? [] : [anchor];
    }
    var n = 0;
    if (from.isAfter(anchor)) {
      n = cycle == BillingCycle.weekly
          ? from.difference(anchor).inDays ~/ 7
          : ((from.year - anchor.year) * 12 + from.month - anchor.month) ~/
                _stepMonths;
    }
    final out = <DateTime>[];
    for (; ; n++) {
      final d = _occurrence(n);
      if (d.isAfter(to)) return out;
      if (!d.isBefore(from)) out.add(d);
    }
  }

  DateTime? nextOnOrAfter(DateTime day) {
    if (cycle == BillingCycle.once) return anchor.isBefore(day) ? null : anchor;
    final start = day.isBefore(anchor) ? anchor : day;
    return occurrences(start, start.add(const Duration(days: 370))).firstOrNull;
  }

  /// The next payment that still has to happen. Skips one already paid, and
  /// stays on one that was put off until the following one comes round.
  DateTime? nextOpen(DateTime today) {
    final next = nextOnOrAfter(today);
    final on = decidedOn;
    if (on == null) return next;
    if (decision == Decision.paid && next != null && !next.isAfter(on)) {
      return nextOnOrAfter(on.add(const Duration(days: 1)));
    }
    return decision == Decision.later && on.isBefore(today) && next != today
        ? on
        : next;
  }

  /// Whether someone asked to be left alone about this until later than [day].
  bool quietOn(DateTime day) =>
      (decision == Decision.later || decision == Decision.cancelling) &&
      (askOn?.isAfter(day) ?? false);

  /// What it costs in a year, or once for a one-time payment.
  int get yearMinor =>
      amountMinor *
      switch (cycle) {
        BillingCycle.once || BillingCycle.yearly => 1,
        BillingCycle.weekly => 52,
        BillingCycle.monthly => 12,
        BillingCycle.quarterly => 4,
      };

  Subscription decided(Decision d, [DateTime? on, DateTime? again]) =>
      Subscription.fromJson({
        ...toJson(),
        'decision': d.name,
        'decided_on': on == null ? null : isoDate(on),
        'ask_on': again == null ? null : isoDate(again),
      });

  Subscription withId(String newId) =>
      Subscription.fromJson({...toJson(), 'id': newId});

  Subscription withLogo(String newLogo) =>
      Subscription.fromJson({...toJson(), 'logo': newLogo});

  Subscription editedOn(DateTime when) => Subscription.fromJson({
    ...toJson(),
    'edited_at': when.toUtc().toIso8601String(),
  });

  /// The same shape is used for the on-device cache and the database row.
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'amount_minor': amountMinor,
    'cycle': cycle.name,
    'anchor_date': isoDate(anchor),
    'color': color,
    'reminders': reminders,
    'minute_of_day': minuteOfDay,
    'note': note,
    'logo': logo,
    'ask': askChoice?.name,
    'decision': decision.name,
    'decided_on': decidedOn == null ? null : isoDate(decidedOn!),
    'ask_on': askOn == null ? null : isoDate(askOn!),
    if (editedAt case final at?) 'edited_at': at.toIso8601String(),
  };

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
    id: j['id'] as String,
    name: j['name'] as String,
    amountMinor: (j['amount_minor'] as num).toInt(),
    cycle: BillingCycle.parse(j['cycle'] as String?),
    anchor: dateOnly(DateTime.parse(j['anchor_date'] as String)),
    color: (j['color'] as num).toInt(),
    reminders: [
      for (final r in (j['reminders'] as List? ?? const [])) (r as num).toInt(),
    ],
    minuteOfDay: (j['minute_of_day'] as num? ?? 540).toInt(),
    note: j['note'] as String? ?? '',
    logo: j['logo'] as String? ?? '',
    askChoice: Ask.values.asNameMap()[j['ask']],
    decision: Decision.parse(j['decision'] as String?),
    decidedOn: _date(j['decided_on']),
    askOn: _date(j['ask_on']),
    editedAt: DateTime.tryParse(j['edited_at'] as String? ?? '')?.toUtc(),
  );
}

DateTime? _date(Object? text) =>
    switch (DateTime.tryParse(text as String? ?? '')) {
      final d? => dateOnly(d),
      null => null,
    };

class Renewal {
  const Renewal(this.sub, this.date);
  final Subscription sub;
  final DateTime date;

  String get key => '${sub.id}@${isoDate(date)}';
}

List<Renewal> renewalsIn(Iterable<Subscription> subs, YearMonth m) {
  final out = [
    for (final s in subs)
      for (final d in s.occurrences(m.first, m.last)) Renewal(s, d),
  ];
  out.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0
        ? byDate
        : a.sub.name.toLowerCase().compareTo(b.sub.name.toLowerCase());
  });
  return out;
}

int sumMinor(Iterable<Renewal> r) =>
    r.fold(0, (total, x) => total + x.sub.amountMinor);

/// "1 week before", "2 days before", "3 hours before", "At the time".
String reminderLabel(int minutes) {
  if (minutes == 0) return 'At the time';
  String unit(int n, String word) => '$n $word${n == 1 ? '' : 's'} before';
  if (minutes % 10080 == 0) return unit(minutes ~/ 10080, 'week');
  if (minutes % 1440 == 0) return unit(minutes ~/ 1440, 'day');
  if (minutes % 60 == 0) return unit(minutes ~/ 60, 'hour');
  return unit(minutes, 'minute');
}

/// "today", "on Monday" or "on 28 December", as read on the day [from].
String dayPhrase(DateTime date, DateTime from) {
  final days = dateOnly(date).difference(dateOnly(from)).inDays;
  if (days == 0) return 'today';
  return days > 0 && days < 7
      ? 'on ${weekdayNames[date.weekday - 1]}'
      : 'on ${date.day} ${monthName(date.month)}';
}

/// What a reminder is about.
enum Reminding {
  /// Keep it, or cancel it?
  keep,

  /// Have you paid it?
  pay,

  /// Did they confirm that it's cancelled?
  confirm,

  /// It was cancelled, so check that nothing was charged.
  check,
}

/// What a reminder says: a title and a line under it. [price] is empty when
/// there is none, or when prices are hidden.
(String, String) reminderText({
  required String name,
  required Reminding kind,
  required DateTime date,
  required DateTime shownOn,
  required String price,
}) {
  final days = dateOnly(date).difference(dateOnly(shownOn)).inDays;
  final day = dayPhrase(date, shownOn);
  final left = days == 1 ? '1 day until' : '$days days until';
  // Short titles: a phone cuts off anything much longer than 25 letters.
  switch (kind) {
    case Reminding.keep:
      final takes = price.isEmpty ? 'charges you' : 'takes $price';
      return days <= 0
          ? ('$name $takes today', 'Still using it?')
          : (
              '$left $name',
              '${takes[0].toUpperCase()}${takes.substring(1)} $day. '
                  'Still using it?',
            );
    case Reminding.pay:
      final it = price.isEmpty ? 'It' : price;
      return days < 0
          ? ('Have you paid $name?', '$it was due $day')
          : days == 0
          ? ('$name is due today', '${price.isEmpty ? '' : '$price. '}Paid it?')
          : ('$left $name', '$it is due $day');
    case Reminding.confirm:
      return ('Did $name confirm?', 'You asked to cancel it.');
    case Reminding.check:
      return (
        '$name shouldn’t charge you today',
        'You cancelled it. Check that nothing was taken.',
      );
  }
}

class PlannedReminder {
  const PlannedReminder(this.renewal, this.fireAt, this.kind);
  final Renewal renewal;

  /// Wall-clock time in the phone's zone, carried as year/month/day/hour/minute.
  final DateTime fireAt;
  final Reminding kind;
}

/// The soonest [limit] reminders after [now]. Android caps an app at 500 pending
/// alarms, so the rest are picked up next time the app is opened.
List<PlannedReminder> planReminders(
  Iterable<Subscription> subs,
  DateTime now, {
  int limit = 200,
}) {
  // Compare wall-clock values only; the zone is applied when scheduling.
  final wallNow = DateTime.utc(
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute,
    now.second,
  );
  final today = dateOnly(now);
  final horizon = today.add(const Duration(days: 400));
  final out = <PlannedReminder>[];
  void add(Subscription s, DateTime date, DateTime fire, Reminding kind) {
    if (fire.isAfter(wallNow)) {
      out.add(PlannedReminder(Renewal(s, date), fire, kind));
    }
  }

  for (final s in subs) {
    final time = Duration(minutes: s.minuteOfDay);
    final on = s.decidedOn;
    if (s.cancelled) {
      if (on != null) add(s, on, on.add(time), Reminding.check);
      continue;
    }
    final kind = s.decision == Decision.cancelling
        ? Reminding.confirm
        : s.ask == Ask.keep
        ? Reminding.keep
        : Reminding.pay;
    final quiet = s.quietOn(today) ? s.askOn : null;
    if (quiet != null) {
      final next = s.nextOpen(quiet);
      if (next != null) add(s, next, quiet.add(time), kind);
    }
    for (final date in s.occurrences(today, horizon)) {
      // Already answered, so there is nothing to ask.
      if (s.decision == Decision.keep && date == on) continue;
      if (s.decision == Decision.paid && on != null && !date.isAfter(on)) {
        continue;
      }
      for (final m in s.reminders.toSet()) {
        final fire = date.add(time).subtract(Duration(minutes: m));
        // Nothing before the day they asked for, and one is enough on it.
        if (quiet != null && !dateOnly(fire).isAfter(quiet)) continue;
        add(s, date, fire, kind);
      }
    }
  }
  out.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return out.length > limit ? out.sublist(0, limit) : out;
}
