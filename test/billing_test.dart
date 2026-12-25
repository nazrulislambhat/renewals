import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/curl.dart';
import 'package:tickpocket/core/money.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

Subscription sub({
  String id = 'a',
  int amount = 0,
  BillingCycle cycle = BillingCycle.monthly,
  required DateTime anchor,
  List<int> reminders = const [1440],
  int minute = 540,
}) => Subscription(
  id: id,
  name: id,
  amountMinor: amount,
  cycle: cycle,
  anchor: anchor,
  color: 0xFF000000,
  reminders: reminders,
  minuteOfDay: minute,
);

List<String> dates(Subscription s, DateTime a, DateTime b) => [
  for (final x in s.occurrences(a, b)) isoDate(x),
];

void main() {
  test(
    'a plan on the 31st uses the last day of short months, then returns',
    () {
      final s = sub(anchor: d(2027, 1, 31));
      expect(dates(s, d(2027, 1, 1), d(2027, 5, 31)), [
        '2027-01-31',
        '2027-02-28',
        '2027-03-31',
        '2027-04-30',
        '2027-05-31',
      ]);
    },
  );

  test('29 February yearly', () {
    final s = sub(anchor: d(2028, 2, 29), cycle: BillingCycle.yearly);
    expect(dates(s, d(2029, 1, 1), d(2032, 12, 31)), [
      '2029-02-28',
      '2030-02-28',
      '2031-02-28',
      '2032-02-29',
    ]);
  });

  test('weekly and quarterly start from any point', () {
    final w = sub(anchor: d(2026, 12, 3), cycle: BillingCycle.weekly);
    expect(dates(w, d(2027, 1, 1), d(2027, 1, 20)), [
      '2027-01-07',
      '2027-01-14',
    ]);
    final q = sub(anchor: d(2026, 11, 30), cycle: BillingCycle.quarterly);
    expect(dates(q, d(2027, 1, 1), d(2027, 6, 30)), [
      '2027-02-28',
      '2027-05-30',
    ]);
  });

  test('nothing before the first renewal; one-time items appear once', () {
    final s = sub(anchor: d(2027, 3, 10));
    expect(s.occurrences(d(2026, 1, 1), d(2027, 3, 9)), isEmpty);
    expect(s.nextOnOrAfter(d(2026, 1, 1)), d(2027, 3, 10));
    final once = sub(anchor: d(2027, 3, 10), cycle: BillingCycle.once);
    expect(dates(once, d(2027, 1, 1), d(2030, 1, 1)), ['2027-03-10']);
    expect(once.nextOnOrAfter(d(2027, 3, 11)), isNull);
  });

  test('monthly totals', () {
    final subs = [
      sub(id: 'x', amount: 1299, anchor: d(2026, 12, 18)),
      sub(id: 'y', amount: 1600, anchor: d(2026, 12, 21)),
      sub(id: 'z', amount: 1200, anchor: d(2027, 1, 2)),
    ];
    expect(sumMinor(renewalsIn(subs, const YearMonth(2026, 12))), 2899);
    expect(sumMinor(renewalsIn(subs, const YearMonth(2027, 1))), 4099);
  });

  test('reminders fire a week, 2 days and 3 hours before', () {
    final s = sub(
      anchor: d(2027, 1, 18),
      cycle: BillingCycle.once,
      reminders: [10080, 2880, 180],
    );
    final plan = planReminders([s], DateTime(2026, 12, 23, 10));
    expect(plan.map((p) => p.fireAt), [
      DateTime.utc(2027, 1, 11, 9),
      DateTime.utc(2027, 1, 16, 9),
      DateTime.utc(2027, 1, 18, 6),
    ]);
  });

  test('past reminders are skipped and the soonest are kept', () {
    final s = sub(anchor: d(2026, 12, 24), reminders: [2880, 60]);
    final plan = planReminders([s], DateTime(2026, 12, 23, 10), limit: 3);
    expect(plan.length, 3);
    expect(plan.first.fireAt, DateTime.utc(2026, 12, 24, 8));
    expect(plan[1].fireAt, DateTime.utc(2027, 1, 22, 9));
  });

  test('labels', () {
    expect(reminderLabel(10080), '1 week before');
    expect(reminderLabel(2880), '2 days before');
    expect(reminderLabel(720), '12 hours before');
  });

  test('what a reminder says', () {
    (String, String) say(Reminding kind, int day, String price) => reminderText(
      name: 'Figma',
      kind: kind,
      date: d(2026, 12, 21),
      shownOn: DateTime.utc(2026, 12, day, 9),
      price: price,
    );
    expect(say(Reminding.keep, 19, '₹1,250'), (
      '2 days until Figma takes ₹1,250',
      'It’s on Monday. Still using it?',
    ));
    expect(say(Reminding.keep, 21, ''), (
      'Figma charges you today',
      'Still using it?',
    ));
    expect(say(Reminding.pay, 20, '₹1,250'), (
      '1 day until Figma is due',
      '₹1,250 on Monday',
    ));
    expect(say(Reminding.pay, 21, ''), ('Figma is due today', 'Today'));
    expect(say(Reminding.pay, 22, '₹1,250'), (
      'Have you paid Figma?',
      '₹1,250 was due on 21 December',
    ));
    expect(say(Reminding.confirm, 20, '').$1, 'Did Figma confirm?');
  });

  test('json round trip', () {
    final s = sub(
      anchor: d(2027, 1, 31),
      amount: 49900,
      reminders: [60, 0],
    ).decided(Decision.later, d(2027, 1, 31), d(2027, 2, 1));
    expect(s.askOn, d(2027, 2, 1));
    expect(Subscription.fromJson(s.toJson()).toJson(), s.toJson());
  });

  test('money', () {
    expect(Currency.inr.format(12345678), '₹1,23,456.78');
    expect(Currency.usd.format(12345678), r'$123,456.78');
    expect(Currency.usd.format(5897), r'$58.97');
    expect(Currency.inr.format(1800000), '₹18,000');
    expect(Currency.usd.format(105), r'$1.05');
    expect(parseMinor('1,499.5'), 149950);
    expect(parseMinor(''), 0);
    expect(parseMinor('12.345'), isNull);
    expect(parseMinor('abc'), isNull);
  });

  test('the page starts flat, stays low and ends hidden', () {
    double top(CurlMesh m) {
      var min = double.infinity;
      for (var i = 1; i < m.positions.length; i += 2) {
        if (m.positions[i] < min) min = m.positions[i];
      }
      return min;
    }

    final flat = CurlMesh(360, 350, 0);
    expect(flat.back, isEmpty);
    expect(top(flat), 0);
    for (var p = 0.0; p <= 1; p += 0.02) {
      expect(top(CurlMesh(360, 350, p)), greaterThan(-140));
    }
    expect(top(CurlMesh(360, 350, 1)), closeTo(0, 0.5));
  });
}
