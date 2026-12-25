import 'billing.dart';
import 'things.dart';

/// Where one item stands today: its next payment and what to ask about it.
class Standing {
  Standing(this.sub, this.today) : next = sub.nextOpen(today);

  final Subscription sub;
  final DateTime today;

  /// Null when it is cancelled, or a one-time payment that is over.
  final DateTime? next;

  /// Negative once a payment that was put off is late.
  int get days => next!.difference(today).inDays;
  bool get live => next != null && !sub.cancelled;
  bool get kept => sub.decision == Decision.keep && sub.decidedOn == next;
  bool get cancelling => sub.decision == Decision.cancelling;

  /// Whether to put it in front of the person now.
  bool get asks {
    if (!live || kept || sub.quietOn(today)) return false;
    if (cancelling) return true;
    if (sub.ask == Ask.pay) return days <= 3;
    // New things are asked about at once. After that, only when it is near.
    return sub.decision == Decision.none || days <= 7;
  }

  String get status {
    if (sub.cancelled) return 'Cancelled';
    if (!live) return sub.decision == Decision.paid ? 'Paid' : 'Finished';
    if (kept) return 'Keeping';
    if (cancelling) return 'Cancelling';
    if (sub.quietOn(today)) return 'Asking tomorrow';
    if (sub.ask == Ask.pay) return asks ? 'Pay this now' : 'To pay';
    return asks ? 'Not decided' : 'Coming up';
  }
}

/// Everything, soonest payment first, with what is over at the end.
class Board {
  Board(Iterable<Subscription> items, this.today) {
    for (final s in items) {
      final x = Standing(s, today);
      (x.live ? live : over).add(x);
    }
    int name(Standing a, Standing b) =>
        a.sub.name.toLowerCase().compareTo(b.sub.name.toLowerCase());
    live.sort((a, b) {
      final first = a.next!.compareTo(b.next!);
      return first != 0 ? first : name(a, b);
    });
    over.sort(name);
  }

  final DateTime today;
  final live = <Standing>[];
  final over = <Standing>[];

  List<Standing> get asking => [
    for (final x in live)
      if (x.asks) x,
  ];

  /// What the first screen shows: the soonest question, or the next payment.
  Standing? get first => asking.firstOrNull ?? live.firstOrNull;

  /// The payment after [x].
  Standing? after(Standing x) {
    final i = live.indexOf(x);
    return i + 1 < live.length ? live[i + 1] : null;
  }

  /// What leaves the account in the next 30 days.
  int get monthMinor {
    final end = today.add(const Duration(days: 30));
    return live.fold(0, (sum, x) {
      final paid = x.sub.decision == Decision.paid ? x.sub.decidedOn : null;
      final n = x.sub
          .occurrences(today, end)
          .where((d) => paid == null || d.isAfter(paid))
          .length;
      return sum + n * x.sub.amountMinor;
    });
  }
}
