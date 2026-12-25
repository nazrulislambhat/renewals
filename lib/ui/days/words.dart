import '../../core/billing.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../core/standing.dart';
import '../../core/things.dart';

/// The line under the big number: what is happening, and what is being asked.
String noteFor(Standing x, Currency currency) {
  final s = x.sub;
  if (x.asks) {
    if (x.cancelling) return 'You asked to cancel it. Did they confirm?';
    if (s.ask == Ask.pay) {
      return x.days > 0 ? 'Paid it already?' : 'Have you paid it?';
    }
    final often = s.amountMinor == 0
        ? ''
        : switch (s.cycle) {
            BillingCycle.once => 'One time. ',
            BillingCycle.yearly => 'Once a year. ',
            _ => '${currency.format(s.yearMinor)} a year. ',
          };
    return '${often}Still using it?';
  }
  if (x.kept) return 'You’re keeping it. Nothing to do.';
  if (s.quietOn(x.today)) return 'We’ll ask you again tomorrow.';
  return 'Nothing to do yet. We’ll remind you.';
}

String inDays(int n) => switch (n) {
  < -1 => '${-n} days ago',
  -1 => 'yesterday',
  0 => 'today',
  1 => 'tomorrow',
  _ => 'in $n days',
};

/// "₹1,499 a month".
String priceEvery(Subscription s, Currency currency) => s.amountMinor == 0
    ? 'Not set'
    : currency.format(s.amountMinor) +
          switch (s.cycle) {
            BillingCycle.once => ' once',
            BillingCycle.weekly => ' a week',
            BillingCycle.monthly => ' a month',
            BillingCycle.quarterly => ' every 3 months',
            BillingCycle.yearly => ' a year',
          };

/// "Mon 28 December", with the year when it isn't this one.
String shortDate(DateTime d, DateTime today) =>
    '${weekdayNames[d.weekday - 1].substring(0, 3)} ${d.day} '
    '${monthName(d.month)}${d.year == today.year ? '' : ' ${d.year}'}';

/// The last day to cancel on, for a heading: "today" or "by Sunday".
String cancelBy(Standing x) {
  final next = x.next;
  if (next == null || x.days <= 1) return 'today';
  final by = next.subtract(const Duration(days: 1));
  return x.days <= 7
      ? 'by ${weekdayNames[by.weekday - 1]}'
      : 'by ${by.day} ${monthName(by.month)}';
}

/// The message that asks a company to cancel.
String cancelMessage(Standing x) {
  final name = x.sub.name;
  // "my gym subscription", but "my Netflix subscription".
  final what = Things.instance.named(name) == null ? name : name.toLowerCase();
  final next = x.next;
  final before = next == null
      ? ''
      : ' before ${next.day} ${monthName(next.month)}';
  return 'Hello, please cancel my $what subscription$before and don’t charge '
      'me again. Please reply to confirm. Thank you.';
}
