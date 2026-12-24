import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/dates.dart';
import '../core/money.dart';
import 'badge.dart';
import 'fit_width.dart';
import 'items_page.dart';
import 'renewal_row.dart' show PriceOf;
import 'theme.dart';
import 'top_nav.dart' show pageWidth;

/// Everything on a computer: a table, with the chosen item's details beside it.
class ItemsTable extends StatelessWidget {
  const ItemsTable({
    super.key,
    required this.search,
    required this.query,
    required this.active,
    required this.finished,
    required this.sort,
    required this.onSort,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.currency,
    required this.today,
  });

  final Widget search;
  final String query;
  final List<(Subscription, DateTime)> active;
  final List<Subscription> finished;
  final ItemSort sort;
  final ValueChanged<ItemSort> onSort;
  final Subscription? selected;
  final ValueChanged<Subscription> onSelect;
  final ValueChanged<Subscription> onEdit;
  final Currency currency;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: pageWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(40, 14, 40, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: BigTitle('Everything')),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: search,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _heads(context),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 40),
                          children: [
                            for (final (s, next) in active)
                              _row(context, s, next),
                            if (active.isEmpty && finished.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  'Nothing called “$query”.',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                            if (finished.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.only(left: 16),
                                child: SectionTitle('Finished'),
                              ),
                              for (final s in finished)
                                _row(context, s, s.anchor),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 36),
                SizedBox(
                  width: 390,
                  child: selected == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 34),
                          child: _Details(
                            item: selected!,
                            currency: currency,
                            today: today,
                            onEdit: () => onEdit(selected!),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _columns = [5, 4, 3, 3];

  Widget _line(List<Widget> cells) => Row(
    children: [
      for (final (i, cell) in cells.indexed)
        Expanded(flex: _columns[i], child: cell),
    ],
  );

  Widget _heads(BuildContext context) {
    final c = context.colors;
    Widget head(String text, [ItemSort? by, bool end = false]) {
      final on = by != null && sort == by;
      final label = Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          color: on ? c.ink : c.muted,
        ),
      );
      return Align(
        alignment: end ? Alignment.centerRight : Alignment.centerLeft,
        child: by == null
            ? label
            : Semantics(
                button: true,
                selected: on,
                child: Tooltip(
                  message: 'Sort by ${text.toLowerCase()}',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onSort(by),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      alignment: end
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: label),
                          if (on)
                            Icon(
                              by == ItemSort.price
                                  ? Icons.arrow_downward
                                  : Icons.arrow_upward,
                              size: 15,
                              color: c.ink,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: _line([
        head('Name', ItemSort.name),
        head('Next payment', ItemSort.next),
        head('Repeats'),
        head('Price', ItemSort.price, true),
      ]),
    );
  }

  Widget _row(BuildContext context, Subscription s, DateTime day) {
    final c = context.colors;
    final on = s.id == selected?.id;
    Widget text(String t, {Color? color, FontWeight? weight}) => Text(
      t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 16, fontWeight: weight, color: color ?? c.ink),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? c.paper : Colors.transparent,
          borderRadius: BorderRadius.circular(on ? 16 : 0),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelect(s),
            child: Container(
              constraints: const BoxConstraints(minHeight: 68),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: on ? Colors.transparent : c.line),
                ),
              ),
              child: _line([
                Row(
                  children: [
                    LogoTile.of(s, size: 44),
                    const SizedBox(width: 14),
                    Expanded(child: text(s.name, weight: FontWeight.w600)),
                    const SizedBox(width: 8),
                  ],
                ),
                text(
                  '${weekdayNames[day.weekday - 1].substring(0, 3)} ${day.day} '
                  '${monthName(day.month)}'
                  '${day.year == today.year ? '' : ' ${day.year}'}',
                ),
                text(s.cycle.label, color: c.muted),
                Align(
                  alignment: Alignment.centerRight,
                  child: FitWidth(
                    child: text(currency.priceOf(s), weight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The page title on a computer.
class BigTitle extends StatelessWidget {
  const BigTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 42,
        height: 1.2,
        letterSpacing: -2,
        fontWeight: FontWeight.w600,
        color: context.colors.ink,
      ),
    ),
  );
}

class _Details extends StatelessWidget {
  const _Details({
    required this.item,
    required this.currency,
    required this.today,
    required this.onEdit,
  });
  final Subscription item;
  final Currency currency;
  final DateTime today;
  final VoidCallback onEdit;

  String get _often => switch (item.cycle) {
    BillingCycle.once => 'once',
    BillingCycle.weekly => 'every week',
    BillingCycle.monthly => 'every month',
    BillingCycle.quarterly => 'every 3 months',
    BillingCycle.yearly => 'every year',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final next = item.nextOnOrAfter(today);
    final days = next?.difference(today).inDays;
    final price = currency.priceOf(item);
    final quiet = TextStyle(fontSize: 15, color: c.muted);

    Widget part(String title, List<Widget> children) => Container(
      margin: const EdgeInsets.only(top: 22),
      padding: const EdgeInsets.only(top: 18),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: quiet)),
          const SizedBox(height: 4),
          ...children,
        ],
      ),
    );

    return Material(
      color: c.paper,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        key: ValueKey(item.id),
        primary: false,
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LogoTile.of(item, size: 80),
                const Spacer(),
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: c.background,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                  ),
                  onPressed: onEdit,
                  child: const Text('Edit'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              item.name,
              style: TextStyle(
                fontSize: 32,
                height: 1.1,
                letterSpacing: -1.3,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              price.isEmpty
                  ? '${_often[0].toUpperCase()}${_often.substring(1)}'
                  : '$price $_often',
              style: TextStyle(fontSize: 17, color: c.muted),
            ),
            part(next == null ? 'Was due' : 'Next payment', [
              Text(
                () {
                  final d = next ?? item.anchor;
                  return '${weekdayNames[d.weekday - 1]} ${d.day} '
                      '${monthName(d.month)}'
                      '${d.year == today.year ? '' : ' ${d.year}'}';
                }(),
                style: TextStyle(
                  fontSize: 22,
                  letterSpacing: -0.6,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              if (days != null)
                Text(
                  switch (days) {
                    0 => 'Today',
                    1 => 'Tomorrow',
                    _ => 'In $days days',
                  },
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: days <= 7 ? c.red : c.muted,
                  ),
                ),
            ]),
            part('Reminders', [
              if (item.reminders.isEmpty)
                Text(
                  'None for this one',
                  style: TextStyle(fontSize: 16, color: c.ink),
                ),
              for (final m in item.reminders)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    reminderLabel(m),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                ),
              if (kIsWeb && item.reminders.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Sent by the Android app', style: quiet),
                ),
            ]),
            if (item.note.isNotEmpty)
              part('Note', [
                const SizedBox(height: 4),
                SelectableText(
                  item.note,
                  style: TextStyle(fontSize: 16, height: 1.45, color: c.ink),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
