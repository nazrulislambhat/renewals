import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/standing.dart';
import 'package:tickpocket/core/things.dart';

void main() {
  final today = DateTime.utc(2026, 12, 25);
  DateTime day(int n) => today.add(Duration(days: n));

  setUpAll(() {
    Things.instance = Things.parse(
      File('assets/icons/things.json').readAsStringSync(),
    );
  });

  Subscription item(
    String name,
    int inDays, {
    int price = 10000,
    BillingCycle cycle = BillingCycle.monthly,
    List<int> reminders = const [2880, 0],
  }) => Subscription(
    id: name,
    name: name,
    amountMinor: price,
    cycle: cycle,
    anchor: day(inDays),
    color: neutralTile,
    reminders: reminders,
  );

  test('every thing has an icon, and names are not repeated', () {
    final t = Things.instance;
    expect(t.all.length, greaterThan(200));
    for (final x in t.all) {
      expect(t.paths[x.icon], startsWith('M'), reason: x.name);
    }
    expect(t.paths, contains(Things.plain));
    expect(
      t.all.map((x) => x.name.toLowerCase()).toSet(),
      hasLength(t.all.length),
    );
  });

  test('finding a thing from what was typed', () {
    final t = Things.instance;
    expect(t.find('House rent')?.name, 'Rent');
    expect(t.find('LIC premium')?.group, 'Insurance');
    expect(t.find('zzz'), isNull);
    expect(t.search('emi').map((x) => x.name), contains('EMI'));
    expect(t.search('emi').map((x) => x.name), isNot(contains('Medicines')));
  });

  test('bills are paid, the rest is kept or cancelled', () {
    expect(item('Rent', 1).ask, Ask.pay);
    expect(item('Car loan', 1).ask, Ask.pay);
    expect(item('Gym', 1).ask, Ask.keep);
    expect(item('Something new', 1).ask, Ask.keep);
    final chosen = Subscription.fromJson({
      ...item('Rent', 1).toJson(),
      'ask': 'keep',
    });
    expect(chosen.ask, Ask.keep);
  });

  test('items saved before this version still load', () {
    final old = item('Rent', 3).toJson()
      ..remove('ask')
      ..remove('decision')
      ..remove('decided_on')
      ..remove('ask_on');
    final s = Subscription.fromJson(old);
    expect(s.decision, Decision.none);
    expect(s.askChoice, isNull);
    expect(s.nextOpen(today), day(3));
  });

  test('the soonest question comes first', () {
    final b = Board([
      item('Music', 18),
      item('Gym', 3),
      item('Rent', 7),
      item('Electricity', 1),
    ], today);
    expect(b.first!.sub.name, 'Electricity');
    expect(b.asking.map((x) => x.sub.name), ['Electricity', 'Gym', 'Music']);
    expect(b.after(b.first!)!.sub.name, 'Gym');
    expect(b.monthMinor, 40000);
  });

  test('keeping answers for one payment only', () {
    final gym = item('Gym', 3).decided(Decision.keep, day(3));
    expect(Standing(gym, today).asks, isFalse);
    expect(Standing(gym, today).status, 'Keeping');
    // The next one is a month away, so it waits until it is near.
    expect(Standing(gym, day(4)).asks, isFalse);
    expect(Standing(gym, DateTime.utc(2027, 1, 22)).asks, isTrue);
    expect(
      planReminders([gym], DateTime(2026, 12, 25, 8)).first.renewal.date,
      DateTime.utc(2027, 1, 28),
    );
  });

  test('paid moves on to the next payment', () {
    final rent = item('Rent', 1).decided(Decision.paid, day(1));
    expect(Standing(rent, today).next, DateTime.utc(2027, 1, 26));
    expect(Standing(rent, today).asks, isFalse);
    final once = item(
      'Rent',
      1,
      cycle: BillingCycle.once,
    ).decided(Decision.paid, day(1));
    expect(Standing(once, today).live, isFalse);
    expect(Standing(once, today).status, 'Paid');
    expect(planReminders([once], DateTime(2026, 12, 25, 8)), isEmpty);
  });

  test('later stays open, even once it is late', () {
    final rent = item('Rent', 0).decided(Decision.later, today, day(1));
    expect(Standing(rent, today).asks, isFalse);
    expect(Standing(rent, today).status, 'Asking tomorrow');
    expect(Standing(rent, day(1)).asks, isTrue);
    expect(Standing(rent, day(1)).days, -1);
    final first = planReminders([rent], DateTime(2026, 12, 25, 8)).first;
    expect(first.fireAt, DateTime.utc(2026, 12, 26, 9));
    expect(first.renewal.date, today);
    // Put off again, it is still the same payment.
    final again = rent.decided(Decision.later, today, day(2));
    expect(Standing(again, day(2)).next, today);
    // Until the next one comes round.
    expect(
      Standing(again, DateTime.utc(2027, 1, 25)).next,
      DateTime.utc(2027, 1, 25),
    );
  });

  test('cancelling is followed up, and cancelled is checked once', () {
    final going = item('Gym', 3).decided(Decision.cancelling, day(3), day(1));
    expect(Standing(going, today).asks, isFalse);
    expect(Standing(going, day(1)).asks, isTrue);
    final plan = planReminders([going], DateTime(2026, 12, 25, 8));
    expect(plan.first.fireAt, DateTime.utc(2026, 12, 26, 9));
    expect(plan.map((p) => p.kind).toSet(), {Reminding.confirm});

    final gone = going.decided(Decision.cancelled, day(3));
    expect(Standing(gone, today).live, isFalse);
    expect(gone.nextOnOrAfter(today), isNull);
    final check = planReminders([gone], DateTime(2026, 12, 25, 8)).single;
    expect(check.kind, Reminding.check);
    expect(check.fireAt, DateTime.utc(2026, 12, 28, 9));
  });

  test('what it costs a year', () {
    expect(item('Gym', 1).yearMinor, 120000);
    expect(item('Gym', 1, cycle: BillingCycle.once).yearMinor, 10000);
    expect(item('Gym', 1, cycle: BillingCycle.weekly).yearMinor, 520000);
  });
}
