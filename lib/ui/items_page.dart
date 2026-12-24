import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/dates.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'badge.dart';
import 'items_table.dart';
import 'line_icon.dart';
import 'renewal_row.dart';
import 'top_nav.dart';
import 'theme.dart';

enum ItemSort {
  next('Next'),
  price('Price'),
  name('Name');

  const ItemSort(this.label);
  final String label;
}

/// Every item in one list, however far away its next date is.
class ItemsPage extends StatefulWidget {
  const ItemsPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.onAddSeveral,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final VoidCallback onAddSeveral;

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  final _query = TextEditingController();
  ItemSort _sort = ItemSort.next;

  /// The item whose details show beside the table.
  String? _selected;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _edit([Subscription? s]) => openEditor(
    context,
    store: widget.store,
    reminders: widget.reminders,
    today: widget.today,
    existing: s,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final c = context.colors;
      final q = _query.text.trim().toLowerCase();
      final active = <(Subscription, DateTime)>[];
      final finished = <Subscription>[];
      for (final s in widget.store.items) {
        if (!s.name.toLowerCase().contains(q)) continue;
        final next = s.nextOnOrAfter(widget.today);
        next == null ? finished.add(s) : active.add((s, next));
      }
      int byName(Subscription a, Subscription b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase());
      active.sort((a, b) {
        final first = switch (_sort) {
          ItemSort.next => a.$2.compareTo(b.$2),
          ItemSort.price => b.$1.amountMinor.compareTo(a.$1.amountMinor),
          ItemSort.name => 0,
        };
        return first != 0 ? first : byName(a.$1, b.$1);
      });
      finished.sort((a, b) => b.anchor.compareTo(a.anchor));

      String when(DateTime d) =>
          '${d.day} ${monthName(d.month)}'
          '${d.year == widget.today.year ? '' : ' ${d.year}'}';
      Widget row(Subscription s, DateTime d) => RenewalRow(
        leading: LogoTile.of(s, size: 42),
        title: s.name,
        subtitle: '${when(d)}, ${s.cycle.label.toLowerCase()}',
        price: widget.store.currency.priceOf(s),
        muted: s.reminders.isEmpty,
        height: 68,
        onTap: () => _edit(s),
      );
      final count = widget.store.items.length;
      final several = Padding(
        padding: const EdgeInsets.only(top: 24),
        child: OutlinedButton(
          onPressed: widget.onAddSeveral,
          child: const Text('Add several at once'),
        ),
      );

      final search = TextField(
        controller: _query,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Search $count ${count == 1 ? 'item' : 'items'}',
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: 16, right: 11),
            child: LineIcon(Line.search, size: 22),
          ),
          prefixIconConstraints: const BoxConstraints(),
          hintStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w500,
            color: c.muted,
          ),
          border: _pill(c.line),
          enabledBorder: _pill(c.line),
          focusedBorder: _pill(c.ink, 2),
          suffixIcon: q.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(_query.clear),
                ),
        ),
      );
      if (isRoomy(context) && count > 0) {
        final all = [...active.map((a) => a.$1), ...finished];
        return ItemsTable(
          search: search,
          query: _query.text.trim(),
          active: active,
          finished: finished,
          sort: _sort,
          onSort: (s) => setState(() => _sort = s),
          selected:
              all.where((s) => s.id == _selected).firstOrNull ??
              all.firstOrNull,
          onSelect: (s) => setState(() => _selected = s.id),
          onEdit: _edit,
          currency: widget.store.currency,
          today: widget.today,
        );
      }

      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: columnWidth(context)),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  isWide(context) ? 14 : 0,
                  20,
                  24,
                ),
                children: [
                  Row(
                    children: [
                      const Expanded(child: PageTitle('Everything')),
                      if (!isWide(context)) AddButton(onPressed: _edit),
                    ],
                  ),
                  if (count == 0) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        'Everything you add shows here, soonest first.',
                        style: TextStyle(fontSize: 16, color: c.muted),
                      ),
                    ),
                    several,
                  ] else ...[
                    const SizedBox(height: 8),
                    search,
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final s in ItemSort.values)
                          ChoiceChip(
                            label: Text(s.label),
                            selected: _sort == s,
                            onSelected: (_) => setState(() => _sort = s),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final (s, next) in active) row(s, next),
                    if (active.isEmpty && finished.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: Text(
                          'Nothing called “${_query.text.trim()}”.',
                          style: TextStyle(fontSize: 16, color: c.muted),
                        ),
                      ),
                    if (finished.isNotEmpty) ...[
                      const SectionTitle('Finished'),
                      for (final s in finished) row(s, s.anchor),
                    ],
                    if (q.isEmpty && !isWide(context)) several,
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

OutlineInputBorder _pill(Color color, [double width = 1]) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(28),
  borderSide: BorderSide(color: color, width: width),
);

/// The large title at the top of a tab.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 52),
    alignment: Alignment.centerLeft,
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 28,
          letterSpacing: -1,
          fontWeight: FontWeight.w600,
          color: context.colors.ink,
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 2),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: context.colors.muted,
        ),
      ),
    ),
  );
}
