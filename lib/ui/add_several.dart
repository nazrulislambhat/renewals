import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/billing.dart';
import '../core/brands.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/logos.dart';
import '../services/reminders.dart';
import 'badge.dart';
import 'line_icon.dart';
import 'setting_row.dart' show pickOne;
import 'top_nav.dart' show isRoomy, isWide;
import 'theme.dart';

const _services = [
  'Netflix', 'YouTube Premium', 'Spotify', 'JioHotstar', 'Amazon Prime', //
  'iCloud', 'Google One', 'ChatGPT', 'Claude', 'Microsoft 365', 'Adobe',
  'Canva', 'Notion', 'LinkedIn', 'Jio', 'Airtel',
];
const _bills = [
  'Rent', 'Electricity', 'Broadband', 'Phone plan', 'Gym', 'Insurance', //
  'Domain name', 'Credit card',
];

/// Choose everything you pay for, then give each a price and a date.
Future<void> openAddSeveral(
  BuildContext context, {
  required AppStore store,
  required Reminders reminders,
  required DateTime today,
  bool offered = false,
}) {
  final page = AddSeveral(
    store: store,
    reminders: reminders,
    today: today,
    offered: offered,
  );
  // Closed only by its own buttons, so a stray tap can't lose what was typed.
  if (isWide(context)) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isRoomy(context) ? 1180 : 640,
            maxHeight: 780,
          ),
          child: page,
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    clipBehavior: Clip.antiAlias,
    builder: (_) => FractionallySizedBox(heightFactor: 0.96, child: page),
  );
}

class _Pick {
  _Pick(this.name, this.logo);
  final String name;

  /// See [LogoRef].
  final String logo;
  final price = TextEditingController();
  BillingCycle cycle = BillingCycle.monthly;
  DateTime? date;

  String get key => _keyOf(name);
}

String _keyOf(String name) => name.trim().toLowerCase();

class AddSeveral extends StatefulWidget {
  const AddSeveral({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    this.offered = false,
  });

  /// The app opened this by itself, rather than being asked to.
  final bool offered;

  final AppStore store;
  final Reminders reminders;
  final DateTime today;

  @override
  State<AddSeveral> createState() => _AddSeveralState();
}

class _AddSeveralState extends State<AddSeveral> {
  final _query = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();

  /// Everything offered or found so far, so unpicking keeps what was typed.
  final _known = <String, _Pick>{};
  final _picked = <String>[];
  late final Set<String> _have = {
    for (final s in widget.store.items) _keyOf(s.name),
  };
  bool _details = false;
  bool _checked = false;
  bool _busy = false;

  List<_Pick> get _picks => [for (final k in _picked) _known[k]!];

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    for (final p in _known.values) {
      p.price.dispose();
    }
    super.dispose();
  }

  _Pick _pick(String name, [String logo = LogoRef.auto]) =>
      _known.putIfAbsent(_keyOf(name), () => _Pick(name.trim(), logo));

  void _toggle(_Pick p) => setState(() {
    if (!_picked.remove(p.key)) _picked.add(p.key);
  });

  void _goTo({required bool details}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _details = details;
      _checked = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _close() async {
    if (_picked.isNotEmpty) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Leave without adding?'),
          content: Text(
            _picked.length == 1
                ? "The one you chose won't be saved."
                : "The ${_picked.length} you chose won't be saved.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Leave'),
            ),
          ],
        ),
      );
      if (leave != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate(_Pick p) async {
    final t = widget.today;
    final first = DateTime(t.year, t.month, t.day);
    final d = await showDatePicker(
      context: context,
      helpText: '${p.name}: next payment',
      initialDate: p.date == null
          ? first
          : DateTime(p.date!.year, p.date!.month, p.date!.day),
      firstDate: first,
      lastDate: DateTime(t.year + 20, 12, 31),
    );
    if (d != null) setState(() => p.date = dateOnly(d));
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _checked = true);
    final prices = _form.currentState!.validate();
    if (!prices || _picks.any((p) => p.date == null)) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final items = [
      for (final p in _picks)
        Subscription(
          id: AppStore.newId(),
          name: p.name,
          amountMinor: parseMinor(p.price.text)!,
          cycle: p.cycle,
          anchor: p.date!,
          color: neutralTile,
          logo: p.logo,
          reminders: usualReminders(p.cycle),
          minuteOfDay: widget.reminders.style.usualMinute,
        ),
    ];
    try {
      await widget.reminders.refreshStatus();
      if (!widget.reminders.allowed && widget.reminders.style.on) {
        await widget.reminders.askPermission();
      }
    } catch (e) {
      // Never lose the items because the question couldn't be asked.
      debugPrint('Could not check notifications: $e');
    }
    await widget.store.saveAll(items);
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          items.length == 1
              ? '${items.first.name} is on your calendar.'
              : '${items.length == 2 ? 'Both' : 'All ${items.length}'} are on '
                    'your calendar.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (popped || _busy) return;
      _details && !isRoomy(context) ? _goTo(details: false) : _close();
    },
    child: isRoomy(context) ? _sideBySide(context) : _oneByOne(context),
  );

  String get _closeLabel => widget.offered ? 'Not now' : 'Cancel';

  /// Phones: choose first, then fill in.
  Widget _oneByOne(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 64,
      leading: _details
          ? IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: _busy ? null : () => _goTo(details: false),
            )
          : null,
      actions: [
        if (!_details)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(onPressed: _close, child: Text(_closeLabel)),
          ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: FilledButton(
        onPressed: _busy || _picked.isEmpty
            ? null
            : _details
            ? _save
            : () => _goTo(details: true),
        child: Text(
          _details
              ? 'Add ${_picked.length} to my calendar'
              : _picked.isEmpty
              ? 'Choose what you have'
              : 'Continue with ${_picked.length}',
        ),
      ),
    ),
    body: _details ? _detailList(context) : _choices(context),
  );

  /// Computers: choose on the left, and the list fills up on the right.
  Widget _sideBySide(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 11,
          child: Padding(
            padding: const EdgeInsets.only(top: 34),
            child: _choices(context),
          ),
        ),
        Expanded(
          flex: 10,
          child: Material(
            color: c.paper,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(36, 26, 36, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Your list',
                            style: TextStyle(
                              fontSize: 26,
                              letterSpacing: -0.9,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _close,
                        child: Text(_closeLabel),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _picked.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              'Choose what you have, and set its price and '
                              'next date here.',
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.4,
                                color: c.muted,
                              ),
                            ),
                          )
                        : Form(
                            key: _form,
                            child: SingleChildScrollView(
                              primary: false,
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final p in _picks) _detail(context, p),
                                ],
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                    ),
                    onPressed: _busy || _picked.isEmpty ? null : _save,
                    child: Text(
                      _picked.isEmpty
                          ? 'Add to my calendar'
                          : 'Add ${_picked.length} to my calendar',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A choice on a computer: a card with its logo and name.
  Widget _card(_Pick p) {
    final c = context.colors;
    final on = _picked.contains(p.key);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? c.button : c.paper,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toggle(p),
          child: Container(
            constraints: const BoxConstraints(minHeight: 108),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                LogoTile(
                  name: p.name,
                  logo: p.logo,
                  color: neutralTile,
                  size: 42,
                ),
                const SizedBox(height: 10),
                Text(
                  p.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: on ? c.onButton : c.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cards(List<_Pick> picks) {
    const across = 4;
    return Column(
      children: [
        for (var i = 0; i < picks.length; i += across)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + across; j++) ...[
                    if (j > i) const SizedBox(width: 10),
                    Expanded(
                      child: j < picks.length
                          ? _card(picks[j])
                          : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _title(BuildContext context, String title, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 32,
              height: 1.08,
              letterSpacing: -1.2,
              fontWeight: FontWeight.w600,
              color: context.colors.ink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          text,
          style: TextStyle(
            fontSize: 16,
            height: 1.4,
            color: context.colors.muted,
          ),
        ),
      ],
    ),
  );

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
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

  Widget _chips(Iterable<_Pick> picks) => isRoomy(context)
      ? _cards(picks.toList())
      : Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in picks)
              FilterChip(
                avatar: Logos.instance.brandFor(p.logo, p.name) == null
                    ? null
                    : LogoTile(
                        name: p.name,
                        logo: p.logo,
                        color: neutralTile,
                        size: 26,
                      ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(p.name),
                selected: _picked.contains(p.key),
                onSelected: (_) => _toggle(p),
              ),
          ],
        );

  Widget _choices(BuildContext context) {
    final typed = _query.text.trim();
    bool isNew(_Pick p) => !_have.contains(p.key);
    final services = [
      for (final n in _services) _pick(n),
    ].where(isNew).toList();
    // A letter suits these better than a company that shares the name.
    final bills = [
      for (final n in _bills) _pick(n, LogoRef.none),
    ].where(isNew).toList();
    final offered = {...services, ...bills};
    final extra = [
      for (final p in _picks)
        if (!offered.contains(p)) p,
    ];

    final List<Widget> found;
    if (typed.isEmpty) {
      found = const [];
    } else {
      final brands = Logos.instance.index.search(typed, limit: 14);
      final exact = brands.any((b) => _keyOf(b.title) == _keyOf(typed));
      found = [
        _chips([
          if (!exact) _pick(typed),
          for (final b in brands) _pick(b.title, _logoOf(b)),
        ]),
        const SizedBox(height: 8),
        Text(
          "Not there? Type its full name and choose it.",
          style: TextStyle(fontSize: 14, color: context.colors.muted),
        ),
      ];
    }

    return SingleChildScrollView(
      controller: _scroll,
      primary: false,
      padding: EdgeInsets.symmetric(
        horizontal: isRoomy(context) ? 36 : 20,
      ).copyWith(bottom: 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(
            context,
            'What do you pay for?',
            isRoomy(context)
                ? 'Choose everything you have.'
                : 'Choose everything you have. Prices and dates come next.',
          ),
          TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search or type a name',
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 16, right: 11),
                child: LineIcon(Line.search, size: 22),
              ),
              prefixIconConstraints: const BoxConstraints(),
              suffixIcon: typed.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_query.clear),
                    ),
            ),
          ),
          if (typed.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...found,
          ] else ...[
            if (extra.isNotEmpty) ...[
              _heading(context, 'You added'),
              _chips(extra),
            ],
            _heading(context, 'Subscriptions'),
            _chips(services),
            _heading(context, 'Home and bills'),
            _chips(bills),
          ],
        ],
      ),
    );
  }

  /// Automatic when the name finds this logo by itself.
  static String _logoOf(Brand b) =>
      b.kind == BrandKind.web || Logos.instance.index.match(b.title) == b
      ? LogoRef.auto
      : LogoRef.brand(b);

  Widget _detailList(BuildContext context) => Form(
    key: _form,
    child: SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(
            context,
            'When is each one due?',
            kIsWeb
                ? 'The next payment date is enough. You can leave the price '
                      'out.'
                : 'The next payment date is enough. You’ll hear a day before, '
                      'and a week before yearly ones too.',
          ),
          for (final p in _picks) _detail(context, p),
        ],
      ),
    ),
  );

  Widget _detail(BuildContext context, _Pick p) {
    final c = context.colors;
    Widget choice(String label, String? value, VoidCallback onTap) => Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            errorText: _checked && value == null ? 'Choose a date' : null,
          ),
          child: value == null
              ? null
              : Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
    final price = TextFormField(
      controller: p.price,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: 'Price',
        prefixText: '${widget.store.currency.symbol} ',
      ),
      validator: (v) =>
          parseMinor(v ?? '') == null ? 'Like 499 or 499.50' : null,
    );
    final repeats = choice('Repeats', p.cycle.label, () async {
      final x = await pickOne(
        context,
        title: p.name,
        value: p.cycle,
        options: {for (final x in BillingCycle.values) x: x.label},
      );
      if (x != null) setState(() => p.cycle = x);
    });
    final date = choice(
      'Next payment',
      p.date == null ? null : friendlyDate(p.date!, widget.today),
      () => _pickDate(p),
    );
    return Container(
      key: ValueKey(p.key),
      padding: const EdgeInsets.only(top: 16, bottom: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LogoTile(
                name: p.name,
                logo: p.logo,
                color: neutralTile,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  p.name,
                  style: TextStyle(
                    fontSize: 18,
                    letterSpacing: -0.3,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove ${p.name}',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _toggle(p);
                  if (_picked.isEmpty) _goTo(details: false);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isRoomy(context) &&
              MediaQuery.textScalerOf(context).scale(16) < 20)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: price),
                const SizedBox(width: 8),
                Expanded(flex: 7, child: repeats),
                const SizedBox(width: 8),
                Expanded(flex: 9, child: date),
              ],
            )
          else if (MediaQuery.textScalerOf(context).scale(16) > 22) ...[
            price,
            const SizedBox(height: 12),
            repeats,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: price),
                const SizedBox(width: 12),
                Expanded(child: repeats),
              ],
            ),
          if (!isRoomy(context) ||
              MediaQuery.textScalerOf(context).scale(16) >= 20) ...[
            const SizedBox(height: 12),
            date,
          ],
        ],
      ),
    );
  }
}
