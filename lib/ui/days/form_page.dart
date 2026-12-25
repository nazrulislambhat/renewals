import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/billing.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../core/things.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../editor_page.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'icons_page.dart';
import 'parts.dart';

/// The price and date of one payment. Closes with true once it is saved.
class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.name,
    this.logo = '',
    this.step,
    this.next,
    this.existing,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final String name;
  final String logo;

  /// "1 of 3", and what comes after this one.
  final String? step, next;
  final Subscription? existing;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  late final _old = widget.existing;
  late final _price = TextEditingController(
    text: switch (_old?.amountMinor ?? 0) {
      0 => '',
      final minor =>
        widget.store.currency
            .format(minor)
            .substring(widget.store.currency.symbol.length),
    },
  );
  late BillingCycle _cycle = _old?.cycle ?? BillingCycle.monthly;
  late DateTime _date =
      _old?.nextOpen(widget.today) ??
      _old?.anchor ??
      widget.today.add(const Duration(days: 30));
  late final DateTime _firstDate = _date;
  late Ask _ask = _old?.ask ?? Things.instance.askFor(widget.name);
  late String _logo = _old?.logo ?? widget.logo;
  bool _busy = false;

  static const _cycles = [
    (BillingCycle.weekly, 'Week', 10),
    (BillingCycle.monthly, 'Month', 12),
    (BillingCycle.quarterly, '3 months', 16),
    (BillingCycle.yearly, 'Year', 9),
    (BillingCycle.once, 'Once', 10),
  ];

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final logo = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => IconsPage(name: widget.name, logo: _logo),
      ),
    );
    if (logo != null && mounted) setState(() => _logo = logo);
  }

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = widget.today;
    final d = await showDatePicker(
      context: context,
      helpText: 'Next payment',
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: DateTime(today.year + 20, 12, 31),
    );
    if (d != null) setState(() => _date = dateOnly(d));
  }

  Future<void> _save() async {
    final minor = parseMinor(_price.text);
    if (_busy || minor == null) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final old = _old;
    final moved = old == null || _date != _firstDate || _cycle != old.cycle;
    // The date they first gave stays the anchor, so the 31st stays the 31st.
    final s = Subscription(
      id: old?.id ?? AppStore.newId(),
      name: widget.name,
      amountMinor: minor,
      cycle: _cycle,
      anchor: moved ? _date : old.anchor,
      color: old?.color ?? neutralTile,
      reminders:
          old?.reminders ?? [if (_cycle == BillingCycle.yearly) 10080, 2880, 0],
      minuteOfDay: old?.minuteOfDay ?? widget.reminders.style.usualMinute,
      note: old?.note ?? '',
      logo: _logo,
      // Only kept when it differs from what the name suggests.
      askChoice: _ask == Things.instance.askFor(widget.name) ? null : _ask,
      decision: moved ? Decision.none : old.decision,
      decidedOn: moved ? null : old.decidedOn,
      askOn: moved ? null : old.askOn,
    );
    await widget.store.save(s);
    navigator.pop(true);
  }

  String get _when {
    final n = _date.difference(widget.today).inDays;
    if (n < 0) return 'That was ${-n == 1 ? 'yesterday' : '${-n} days ago'}.';
    final day = switch (n) {
      0 => 'That’s today.',
      1 => 'That’s tomorrow.',
      _ => 'That’s in $n days.',
    };
    // How often to remind is chosen on its own page once it is saved.
    if (_old != null) return day;
    return '$day We’ll remind you ${n > 2 ? '2 days before' : 'on the day'}.';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final minor = parseMinor(_price.text);
    final next = widget.next;
    return DaysPage(
      trailing: _old != null
          ? LineButton(
              'More options',
              onPressed: () => unawaited(
                Navigator.of(context).pushReplacement<void, bool>(
                  MaterialPageRoute(
                    builder: (_) => EditorPage(
                      store: widget.store,
                      reminders: widget.reminders,
                      today: widget.today,
                      existing: _old,
                    ),
                  ),
                ),
              ),
            )
          : widget.step == null
          ? null
          : Text(
              widget.step!,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
            ),
      bottom: [
        MainButton(
          minor == null
              ? 'Check the price'
              : _old != null
              ? 'Save'
              : minor == 0
              ? 'Add without a price'
              : next == null
              ? 'Save'
              : 'Next: $next',
          onPressed: minor == null ? null : () => unawaited(_save()),
        ),
      ],
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              label: 'Change the icon',
              excludeSemantics: true,
              onTap: _pickIcon,
              child: Material(
                color: c.accent,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: _pickIcon,
                  child: SizedBox.square(
                    dimension: 72,
                    child: Center(
                      child: ArtIcon(
                        IconArt.of(_logo, widget.name),
                        size: 50,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BigTitle(
                    widget.name,
                    size: widget.name.length > 22
                        ? 24
                        : widget.name.length > 12
                        ? 30
                        : 42,
                  ),
                  Transform.translate(
                    offset: const Offset(-8, 0),
                    child: LineButton('Change the icon', onPressed: _pickIcon),
                  ),
                ],
              ),
            ),
          ],
        ),
        const FieldLabel('What does it cost?', top: 14),
        MediaQuery.withNoTextScaling(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(widget.store.currency.symbol, style: _big(c.ink)),
              const SizedBox(width: 2),
              Expanded(
                child: Semantics(
                  label: 'What does it cost?',
                  child: TextField(
                    controller: _price,
                    autofocus: _old == null,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [_PriceFormat(widget.store.currency)],
                    onChanged: (_) => setState(() {}),
                    style: _big(c.ink),
                    cursorColor: c.accent,
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: _big(c.faint),
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Container(height: 3, color: c.ink),
        const FieldLabel('How often?'),
        ChoiceRow(
          shares: [for (final (_, _, share) in _cycles) share],
          children: [
            for (final (cycle, label, _) in _cycles)
              Choice(
                label,
                on: _cycle == cycle,
                onTap: () => setState(() => _cycle = cycle),
              ),
          ],
        ),
        const FieldLabel('When is the next payment?'),
        Semantics(
          button: true,
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: c.ink, width: 2),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _pickDate,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        fullDate(_date),
                        style: const TextStyle(fontSize: 19),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.edit_calendar_outlined, color: c.ink, size: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
        const FieldLabel('What should we ask you?'),
        ChoiceRow(
          children: [
            for (final (ask, label) in const [
              (Ask.keep, 'Keep or cancel?'),
              (Ask.pay, 'Have you paid?'),
            ])
              Choice(
                label,
                on: _ask == ask,
                onTap: () => setState(() => _ask = ask),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(_when, style: const TextStyle(fontSize: 16, height: 1.4)),
      ],
    );
  }

  static TextStyle _big(Color color) => TextStyle(
    fontFamily: 'Instrument Sans',
    fontFamilyFallback: const ['Rupee'],
    fontSize: 60,
    height: 1.1,
    fontWeight: FontWeight.w600,
    letterSpacing: -3,
    color: color,
  );
}

/// Puts the commas in as someone types: 18000 becomes 18,000.
class _PriceFormat extends TextInputFormatter {
  const _PriceFormat(this.currency);
  final Currency currency;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue now,
  ) {
    final typed = now.text.replaceAll(RegExp('[^0-9.]'), '');
    final dot = typed.indexOf('.');
    var whole = dot < 0 ? typed : typed.substring(0, dot);
    whole = whole.replaceFirst(RegExp('^0+(?=[0-9])'), '');
    if (whole.length > 9) return old;
    var text = whole.isEmpty ? '' : currency.group(whole);
    if (dot >= 0) {
      final rest = typed.substring(dot + 1).replaceAll('.', '');
      text =
          '${text.isEmpty ? '0' : text}.'
          '${rest.length > 2 ? rest.substring(0, 2) : rest}';
    }
    // Stay after the same digit, wherever the commas went.
    final end = now.selection.end < 0 ? now.text.length : now.selection.end;
    final digits = now.text
        .substring(0, end)
        .replaceAll(RegExp('[^0-9.]'), '')
        .length;
    var at = 0, seen = 0;
    while (at < text.length && seen < digits) {
      if (text[at] != ',') seen++;
      at++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: end == now.text.length ? text.length : at,
      ),
    );
  }
}
