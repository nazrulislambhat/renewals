import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/billing.dart';
import '../../core/standing.dart';
import '../../core/things.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'cancel_page.dart';
import 'form_page.dart';
import 'parts.dart';
import 'words.dart';

/// One payment: what it costs, when it is, and what was decided about it.
class OnePage extends StatelessWidget {
  const OnePage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.id,
  });
  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final String id;

  Future<void> _cancel(BuildContext context, Standing x) async {
    final navigator = Navigator.of(context);
    await startCancelling(store, x);
    final gone = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => CancelPage(store: store, item: x),
      ),
    );
    if (gone != true) return;
    await store.decide(id, Decision.cancelled, x.next);
    await navigator.push(cut<void>(GonePage(store: store, item: x)));
  }

  Future<void> _delete(BuildContext context, Subscription s) async {
    final navigator = Navigator.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete ${s.name}?'),
        content: const Text('It leaves your list for good.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    navigator.pop();
    await store.delete(s.id);
  }

  void _toggle(Subscription s, int minutes) {
    final now = {...s.reminders};
    now.contains(minutes) ? now.remove(minutes) : now.add(minutes);
    unawaited(
      store.save(
        Subscription.fromJson({
          ...s.toJson(),
          'reminders': now.toList()..sort((a, b) => b.compareTo(a)),
        }),
      ),
    );
    if (now.contains(minutes)) unawaited(reminders.askIfNeeded());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final s = store.find(id);
      // Deleted here or on another phone.
      if (s == null) return const DaysPage(children: []);
      return _page(context, Standing(s, today));
    },
  );

  Widget _page(BuildContext context, Standing x) {
    final c = context.colors, s = x.sub, next = x.next;
    final colour = x.asks ? c.red : c.ink;
    return DaysPage(
      bottom: _actions(context, x),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: !x.live
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Tick(size: 110, color: c.ink),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            x.days == 0 ? 'Today' : '${x.days.abs()}',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: x.days == 0 ? 84 : 150,
                              height: 0.86,
                              fontWeight: FontWeight.w600,
                              letterSpacing: x.days == 0 ? -4 : -11,
                              color: colour,
                            ),
                          ),
                          if (x.days != 0) ...[
                            const SizedBox(width: 18),
                            Text(
                              '${x.days.abs() == 1 ? 'day' : 'days'}'
                              '${x.days < 0 ? ' late' : ''}',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: 30,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -1.2,
                                color: colour,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            ArtIcon(IconArt.item(s), size: 120, color: colour),
          ],
        ),
        const SizedBox(height: 22),
        BigTitle(s.name, size: s.name.length > 18 ? 32 : 42),
        const SizedBox(height: 18),
        for (final (label, value) in [
          ('Price', priceEvery(s, store.currency)),
          if (next != null && !s.cancelled)
            (x.days < 0 ? 'Was due' : 'Next payment', shortDate(next, today)),
          ('Status', x.status),
          if (s.note.isNotEmpty) ('Note', s.note),
        ])
          MergeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line, width: 1.5)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (x.live) ...[
          const FieldLabel('How many days before should we ask?', top: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in ({
                10080,
                2880,
                0,
                ...s.reminders,
              }.toList()..sort((a, b) => b.compareTo(a))))
                SizedBox(
                  width: 104,
                  child: Choice(
                    switch (m) {
                      0 => 'Same day',
                      10080 => '7 days',
                      _ => reminderLabel(m).replaceAll(' before', ''),
                    },
                    on: s.reminders.contains(m),
                    onTap: () => _toggle(s, m),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _actions(BuildContext context, Standing x) {
    final c = context.colors, s = x.sub;
    void pop() => Navigator.pop(context);
    Future<void> decide(Decision d, [DateTime? on, DateTime? again]) async {
      pop();
      await store.decide(id, d, on, again);
    }

    if (!x.live) {
      return [
        if (s.cancelled)
          MainButton(
            'I still have it',
            outline: c.ink,
            onPressed: () => unawaited(store.decide(id, Decision.none)),
          ),
        LineButton(
          'Delete it',
          onPressed: () => unawaited(_delete(context, s)),
        ),
      ];
    }
    final Widget main;
    if (x.cancelling) {
      main = ChoiceRow(
        children: [
          MainButton(
            'Keep it',
            outline: c.ink,
            onPressed: () => unawaited(decide(Decision.keep, x.next)),
          ),
          MainButton(
            'It’s cancelled',
            onPressed: () async {
              final navigator = Navigator.of(context);
              await store.decide(id, Decision.cancelled, x.next);
              await navigator.push(cut<void>(GonePage(store: store, item: x)));
            },
          ),
        ],
      );
    } else if (s.ask == Ask.pay) {
      main = MainButton(
        'I’ve paid it',
        onPressed: () => unawaited(decide(Decision.paid, x.next)),
      );
    } else {
      main = ChoiceRow(
        children: [
          MainButton(
            'Cancel',
            outline: c.ink,
            onPressed: () => unawaited(_cancel(context, x)),
          ),
          if (!x.kept)
            MainButton(
              'Keep',
              onPressed: () => unawaited(decide(Decision.keep, x.next)),
            ),
        ],
      );
    }
    return [
      main,
      // Pressed Paid by mistake: put the last one back.
      if (s.decision == Decision.paid &&
          x.next!.isAfter(s.decidedOn!) &&
          !s.decidedOn!.isBefore(today))
        LineButton(
          'I haven’t paid the last one',
          onPressed: () => unawaited(store.decide(id, Decision.none)),
        ),
      LineButton(
        'Change the price or date',
        onPressed: () => unawaited(
          Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => FormPage(
                store: store,
                reminders: reminders,
                today: today,
                name: s.name,
                existing: s,
              ),
            ),
          ),
        ),
      ),
    ];
  }
}
