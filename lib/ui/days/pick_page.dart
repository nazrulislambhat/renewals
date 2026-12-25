import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/brands.dart';
import '../../core/things.dart';
import '../../data/store.dart';
import '../../services/logos.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'form_page.dart';
import 'parts.dart';

/// Tick everything you pay for, then give each a price and a date.
class PickPage extends StatefulWidget {
  const PickPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
  });
  final AppStore store;
  final Reminders reminders;
  final DateTime today;

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  final _query = TextEditingController();
  final _scroll = ScrollController();

  /// Name to logo, in the order they were ticked.
  final _picked = <String, String>{};

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(String name, String logo) {
    setState(() {
      if (_picked.remove(name) == null) _picked[name] = logo;
      _query.clear();
    });
  }

  /// One at a time. Each is saved as it is finished, so going back only
  /// leaves the rest.
  Future<void> _next() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final navigator = Navigator.of(context);
    final all = _picked.entries.toList();
    for (final (i, MapEntry(key: name, value: logo)) in all.indexed) {
      final saved = await navigator.push<bool>(
        MaterialPageRoute(
          builder: (_) => FormPage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            name: name,
            logo: logo,
            step: all.length > 1 ? '${i + 1} of ${all.length}' : null,
            next: i + 1 < all.length ? all[i + 1].key : null,
          ),
        ),
      );
      if (!mounted) return;
      if (saved != true) {
        setState(() {});
        return;
      }
      _picked.remove(name);
    }
    final reminders = widget.reminders;
    navigator.popUntil((r) => r.isFirst);
    await reminders.askIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.text.trim();
    final things = Things.instance.search(q);
    final known = {for (final t in Things.instance.all) t.name.toLowerCase()};
    final rows = <Widget>[];
    void head(String text) => rows.add(
      Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
    void row(String name, String logo) => rows.add(
      _Pick(
        key: ValueKey(name),
        name: name,
        art: IconArt.of(logo, name),
        on: _picked.containsKey(name),
        onTap: () => _toggle(name, logo),
      ),
    );

    if (q.isEmpty) {
      final own = [
        for (final e in _picked.entries)
          if (!known.contains(e.key.toLowerCase())) e,
      ];
      if (own.isNotEmpty) head('Yours');
      for (final e in own) {
        row(e.key, e.value);
      }
      String? group;
      for (final t in things) {
        if (t.group != group) head(group = t.group);
        row(t.name, LogoRef.auto);
      }
    } else {
      for (final t in things.take(12)) {
        row(t.name, LogoRef.auto);
      }
      final companies = [
        if (q.length > 1)
          for (final b in Logos.instance.index.search(q, limit: 8))
            if (!known.contains(b.title.toLowerCase())) b,
      ];
      if (companies.isNotEmpty) head('Companies');
      for (final b in companies) {
        row(b.title, b.kind == BrandKind.web ? LogoRef.auto : LogoRef.brand(b));
      }
      final taken = {
        for (final t in things) t.name.toLowerCase(),
        for (final b in companies) b.title.toLowerCase(),
      };
      if (!taken.contains(q.toLowerCase())) {
        head('Or add your own');
        row(q[0].toUpperCase() + q.substring(1), LogoRef.auto);
      }
    }

    final n = _picked.length;
    return DaysFrame(
      bottom: [
        MainButton(
          n == 0
              ? 'Tick at least one'
              : n == 1
              ? 'Add 1 price'
              : 'Add $n prices',
          onPressed: n == 0 ? null : () => unawaited(_next()),
        ),
      ],
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(24, 10, 24, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BigTitle('What do you\npay for?'),
                  FieldLabel('Search, or type your own', top: 18),
                ],
              ),
            ),
          ),
          // Always within reach, however far down the list someone is.
          PinnedHeaderSliver(
            child: ColoredBox(
              color: context.colors.background,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
                child: Semantics(
                  label: 'Search, or type your own',
                  child: _field(q),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            sliver: SliverList.list(children: rows),
          ),
        ],
      ),
    );
  }

  Widget _field(String q) => TextField(
    controller: _query,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.done,
    inputFormatters: [LengthLimitingTextInputFormatter(60)],
    style: const TextStyle(fontSize: 20),
    decoration: InputDecoration(
      suffixIcon: q.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close),
              onPressed: () => setState(_query.clear),
            ),
    ),
    onChanged: (_) {
      setState(() {});
      if (_scroll.hasClients) _scroll.jumpTo(0);
    },
  );
}

class _Pick extends StatelessWidget {
  const _Pick({
    super.key,
    required this.name,
    required this.art,
    required this.on,
    required this.onTap,
  });
  final String name;
  final IconArt art;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      checked: on,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line, width: 1.5)),
          ),
          child: Row(
            children: [
              ArtIcon(art, size: 36, color: c.ink),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? c.accent : null,
                  border: Border.all(color: on ? c.accent : c.ink, width: 2.5),
                ),
                child: on ? const Tick(size: 18, color: Colors.white) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
