import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/billing.dart';
import '../core/brands.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/things.dart';
import '../data/store.dart';
import '../services/logos.dart';
import '../services/reminders.dart';
import 'badge.dart';
import 'fit_width.dart';
import 'logo_picker.dart';
import 'theme.dart';

const _palette = <(int, String)>[
  (neutralTile, 'Grey'),
  (0xFF111113, 'Black'),
  (0xFF2563EB, 'Blue'),
  (0xFF0F766E, 'Teal'),
  (0xFF16A34A, 'Green'),
  (0xFFF59E0B, 'Amber'),
  (0xFFEA580C, 'Orange'),
  (0xFFDC2626, 'Red'),
  (0xFFDB2777, 'Pink'),
  (0xFF7C3AED, 'Violet'),
];

const _presets = [10080, 4320, 2880, 1440, 720, 180, 60, 0];

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    this.existing,
    this.startDate,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final Subscription? existing;
  final DateTime? startDate;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final _form = GlobalKey<FormState>();
  late final _s = widget.existing;
  late final _name = TextEditingController(text: _s?.name);
  late final _price = TextEditingController(
    text: _s == null || _s.amountMinor == 0
        ? ''
        : _s.amountMinor % 100 == 0
        ? '${_s.amountMinor ~/ 100}'
        : '${_s.amountMinor ~/ 100}.'
              '${(_s.amountMinor % 100).toString().padLeft(2, '0')}',
  );
  late final _note = TextEditingController(text: _s?.note);
  late BillingCycle _cycle = _s?.cycle ?? BillingCycle.monthly;
  late DateTime _anchor = _s?.anchor ?? widget.startDate ?? widget.today;
  late int _minute = _s?.minuteOfDay ?? widget.reminders.style.usualMinute;
  late int _color = _s?.color ?? neutralTile;
  late final Set<int> _reminders = {...?_s?.reminders, if (_s == null) 1440};
  bool _busy = false;

  /// What is saved. Stays automatic until the user picks something.
  late String _logo = _s?.logo ?? LogoRef.auto;
  bool _chosen = false;

  /// A logo fetched for the current name, while still automatic.
  String? _fetched;
  Future<void>? _search;
  bool _searching = false;
  Timer? _debounce;
  int _lookup = 0;

  @override
  void initState() {
    super.initState();
    _chosen = _logo != LogoRef.auto;
    _name.addListener(_onName);
    if (!_chosen) _findLogo();
  }

  String _lastName = '';

  void _onName() {
    if (_chosen || _name.text == _lastName) return;
    _lastName = _name.text;
    _lookup++;
    setState(() {
      _fetched = null;
      _searching = false;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _findLogo);
  }

  /// Catalogue logos appear by themselves; this handles the rest.
  void _findLogo() {
    final brand = Logos.instance.index.match(_name.text);
    if (brand == null || brand.kind != BrandKind.web) return;
    final run = ++_lookup;
    if (mounted) setState(() => _searching = true);
    _search = Logos.instance.forService(brand).then((logo) {
      if (!mounted || run != _lookup || _chosen) return;
      setState(() {
        _searching = false;
        _fetched = logo;
      });
    });
  }

  String get _shownLogo => _fetched ?? _logo;

  bool get _hasLogo =>
      _shownLogo.startsWith('img:') ||
      _shownLogo.startsWith('icon:') ||
      (_shownLogo == LogoRef.auto &&
          Things.instance.find(_name.text) != null) ||
      Logos.instance.brandFor(_shownLogo, _name.text) != null;

  String get _logoStatus {
    if (_searching) return 'Looking for the logo…';
    if (_chosen) return _hasLogo ? 'Logo chosen' : 'Using a letter';
    if (_hasLogo) return 'Logo added automatically';
    return _name.text.trim().isEmpty
        ? 'The logo appears as you type'
        : 'No logo found for this name';
  }

  Future<void> _pickLogo() async {
    FocusScope.of(context).unfocus();
    final ref = await showLogoPicker(context, name: _name.text.trim());
    if (ref == null || !mounted) return;
    _debounce?.cancel();
    _lookup++;
    setState(() {
      _logo = ref;
      _chosen = ref != LogoRef.auto;
      _fetched = null;
      _searching = false;
    });
    if (!_chosen) _findLogo();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  TimeOfDay get _time => TimeOfDay(hour: _minute ~/ 60, minute: _minute % 60);

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime(_anchor.year, _anchor.month, _anchor.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(widget.today.year + 20, 12, 31),
    );
    if (d != null) setState(() => _anchor = dateOnly(d));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _minute = t.hour * 60 + t.minute);
  }

  Future<void> _addCustom() async {
    final m = await showDialog<int>(
      context: context,
      builder: (_) => const _CustomReminderDialog(),
    );
    if (m != null) setState(() => _reminders.add(m));
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Saved before the logo arrived: give it a moment. If it takes longer, the
    // app fills it in afterwards.
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      _findLogo();
    }
    if (_searching) {
      await _search?.timeout(const Duration(seconds: 3), onTimeout: () {});
    }
    // An answer was about one payment, so a new date or rhythm clears it.
    final same = _s?.anchor == _anchor && _s?.cycle == _cycle;
    final s = Subscription(
      id: _s?.id ?? AppStore.newId(),
      name: _name.text.trim(),
      amountMinor: parseMinor(_price.text)!,
      cycle: _cycle,
      anchor: _anchor,
      color: _color,
      reminders: _reminders.toList()..sort((a, b) => b.compareTo(a)),
      minuteOfDay: _minute,
      note: _note.text.trim(),
      logo: _shownLogo,
      askChoice: _s?.askChoice,
      decision: same ? _s!.decision : Decision.none,
      decidedOn: same ? _s!.decidedOn : null,
      askOn: same ? _s!.askOn : null,
    );
    // Ask only now, when the reason is obvious.
    if (s.reminders.isNotEmpty) await widget.reminders.askIfNeeded();
    await widget.store.save(s);
    navigator.pop();

    if (kIsWeb) {
      messenger.showSnackBar(const SnackBar(content: Text('Saved.')));
    } else if (s.reminders.isNotEmpty) {
      final plan = planReminders([s], DateTime.now());
      final next = plan.isEmpty ? null : plan.first.fireAt;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            !widget.reminders.style.on
                ? 'Saved. Reminders are off in Settings, so none will arrive.'
                : next == null
                ? 'Saved. All its reminder times have already passed.'
                : 'Saved. Next reminder ${next.day} ${shortMonth(next.month)}, '
                      '${_clock(next.hour, next.minute)}'
                      '${widget.reminders.exact ? '' : '. It may arrive late.'}',
          ),
          action:
              next == null ||
                  widget.reminders.exact ||
                  !widget.reminders.style.on
              ? null
              : SnackBarAction(
                  label: 'Make exact',
                  onPressed: widget.reminders.askExact,
                ),
        ),
      );
    }
  }

  static String _clock(int h, int m) =>
      '${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} '
      '${h < 12 ? 'AM' : 'PM'}';

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete ${_s!.name}?'),
        content: const Text(
          'It leaves your calendar and its reminders are cancelled. This '
          "doesn't cancel the subscription itself.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await widget.store.delete(_s!.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chips = {..._presets, ..._reminders}.toList()
      ..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(
        title: Text(_s == null ? 'Add renewal' : 'Edit renewal'),
        actions: [
          if (_s != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Save'),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Change logo. $_logoStatus',
                  excludeSemantics: true,
                  onTap: _pickLogo,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _pickLogo,
                    child: LogoTile(
                      name: _name.text,
                      logo: _shownLogo,
                      color: _color,
                      size: 58,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: TextFormField(
                    controller: _name,
                    autofocus: _s == null,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [LengthLimitingTextInputFormatter(60)],
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'Netflix, rent, passport',
                    ),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Give it a name' : null,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _logoStatus,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _pickLogo,
                  child: Text(_hasLogo ? 'Change logo' : 'Add a logo'),
                ),
              ],
            ),
            // The colour only matters for a letter tile.
            if (!_hasLogo && !_searching)
              Wrap(
                children: [
                  for (final (value, label) in _palette)
                    Semantics(
                      button: true,
                      selected: value == _color,
                      label: label,
                      child: InkResponse(
                        radius: 24,
                        onTap: () => setState(() => _color = value),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Container(
                              width: 30,
                              height: 30,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  width: 2,
                                  color: value == _color
                                      ? c.ink
                                      : Colors.transparent,
                                ),
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(value),
                                  border: Border.all(color: c.paperEdge),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Price (optional)',
                prefixText: '${widget.store.currency.symbol} ',
              ),
              validator: (v) => parseMinor(v ?? '') == null
                  ? 'Enter a price like 499 or 499.50'
                  : null,
            ),
            const _Heading('Repeats'),
            Wrap(
              spacing: 8,
              children: [
                for (final x in BillingCycle.values)
                  ChoiceChip(
                    label: Text(x.label),
                    selected: _cycle == x,
                    onSelected: (_) => setState(() => _cycle = x),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _PickRow(
              label: _cycle == BillingCycle.once ? 'Due on' : 'First renewal',
              value:
                  '${_anchor.day} ${monthName(_anchor.month)} '
                  '${_anchor.year}',
              onTap: _pickDate,
            ),
            _PickRow(
              label: 'Time',
              value: _time.format(context),
              onTap: _pickTime,
            ),
            const _Heading('Remind me'),
            Wrap(
              spacing: 8,
              children: [
                for (final m in chips)
                  FilterChip(
                    label: Text(reminderLabel(m)),
                    selected: _reminders.contains(m),
                    onSelected: (on) => setState(
                      () => on ? _reminders.add(m) : _reminders.remove(m),
                    ),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text('Custom'),
                  onPressed: _addCustom,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _reminders.isEmpty
                    ? 'No reminders for this one.'
                    : 'Counted back from ${_time.format(context)} on the day.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _note,
              maxLines: 3,
              minLines: 1,
              inputFormatters: [LengthLimitingTextInputFormatter(500)],
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.label,
    required this.value,
    required this.onTap,
  });
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: FitWidth(
      child: Text(
        value,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: context.colors.ink,
        ),
      ),
    ),
    onTap: onTap,
  );
}

class _CustomReminderDialog extends StatefulWidget {
  const _CustomReminderDialog();

  @override
  State<_CustomReminderDialog> createState() => _CustomReminderDialogState();
}

class _CustomReminderDialogState extends State<_CustomReminderDialog> {
  final _count = TextEditingController(text: '2');
  int _unit = 1440;
  String? _error;

  static const _units = {
    1: 'Minutes',
    60: 'Hours',
    1440: 'Days',
    10080: 'Weeks',
  };

  /// Matches the limit in the database.
  static const _max = 60 * 24 * 365;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  void _add() {
    final total = (int.tryParse(_count.text) ?? 0) * _unit;
    if (total < 1 || total > _max) {
      setState(() => _error = 'From 1 minute to 1 year');
      return;
    }
    Navigator.pop(context, total);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Remind me before'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _count,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: InputDecoration(
              labelText: 'How many',
              errorText: _error,
            ),
            onSubmitted: (_) => _add(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final e in _units.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _unit == e.key,
                  onSelected: (_) => setState(() => _unit = e.key),
                ),
            ],
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _add, child: const Text('Add')),
    ],
  );
}
