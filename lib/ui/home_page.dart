import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/config.dart';
import '../core/dates.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'badge.dart' show LogoTile, PulseBus;
import 'brand_mark.dart';
import 'fit_width.dart';
import 'flip_calendar.dart';
import 'items_page.dart' show PageTitle;
import 'line_icon.dart';
import 'renewal_row.dart';
import 'rolling_text.dart';
import 'top_nav.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({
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
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _bus = PulseBus();
  final _scroll = ScrollController();

  /// What the calendar shows, and what the total and list show. The second
  /// waits for the page to land, so the change is never hidden behind it.
  late YearMonth _month = YearMonth.of(widget.today);
  late YearMonth _settled = _month;

  Set<int> _visible = {};
  double _rowHeight = 64;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    widget.store.addListener(_loadLogos);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadLogos();
  }

  /// A page is captured one frame after it is built, so its pictures must be
  /// ready beforehand or the turning sheet would show blanks.
  void _loadLogos() {
    for (final s in widget.store.items) {
      final image = LogoTile.imageFor(s.logo, s.name);
      if (image != null) {
        precacheImage(image, context, onError: (_, _) {});
      }
    }
  }

  @override
  void didUpdateWidget(HomePage old) {
    super.didUpdateWidget(old);
    // The app was left open past midnight into a new month.
    if (_month == YearMonth.of(old.today) && old.today != widget.today) {
      _month = YearMonth.of(widget.today);
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_loadLogos);
    _scroll.dispose();
    _bus.dispose();
    super.dispose();
  }

  List<Renewal> _rows() {
    final all = renewalsIn(widget.store.items, _settled);
    final current = _settled == YearMonth.of(widget.today);
    return current
        ? [
            for (final r in all)
              if (!r.date.isBefore(widget.today)) r,
          ]
        : all;
  }

  Set<int> _inView(int count) {
    final p = _scroll.position;
    // A row counts once 60% of it is showing.
    final first = ((p.pixels - _rowHeight * 0.4) / _rowHeight).ceil();
    final last =
        ((p.pixels + p.viewportDimension - _rowHeight * 0.6) / _rowHeight)
            .floor();
    return {
      for (var i = first; i <= last; i++)
        if (i >= 0 && i < count) i,
    };
  }

  void _onScroll() {
    final rows = _rows();
    final now = _inView(rows.length);
    if (_visible.isNotEmpty) {
      for (final i in now.difference(_visible)) {
        _bus.pulse(rows[i].key);
      }
    }
    _visible = now;
  }

  void _settle() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _visible = {};
    setState(() => _settled = _month);
  }

  Future<void> _edit([Subscription? s, DateTime? on]) => openEditor(
    context,
    store: widget.store,
    reminders: widget.reminders,
    today: widget.today,
    existing: s,
    startDate: on,
  );

  /// "renewed", "due today", "due in 4 days".
  String _when(DateTime day) => switch (day.difference(widget.today).inDays) {
    < 0 => 'renewed',
    0 => 'due today',
    1 => 'due tomorrow',
    final n => 'due in $n days',
  };

  /// "Saturday, in 2 days", with the date once it is further away.
  String _whenLong(DateTime day) {
    final n = day.difference(widget.today).inDays;
    if (n == 0 || n == 1) return dayWord(day, widget.today);
    final weekday = weekdayNames[day.weekday - 1];
    return n > 0 && n < 14
        ? '$weekday, in $n days'
        : '$weekday ${day.day} ${monthName(day.month)}';
  }

  void _openDay(DateTime day, List<Renewal> due) {
    if (due.isEmpty) {
      _edit(null, day);
      return;
    }
    // On a computer, one thing on a day opens straight away.
    if (isWide(context) && due.length == 1) {
      _edit(due.first.sub);
      return;
    }
    _showPanel(
      (sheet, top) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, top, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${weekdayNames[day.weekday - 1]} ${day.day} '
                '${monthName(day.month)}',
                style: const TextStyle(
                  fontSize: 24,
                  letterSpacing: -0.6,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (sumMinor(due) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${widget.store.currency.format(sumMinor(due))} '
                    '${_when(day)}',
                    style: TextStyle(fontSize: 16, color: context.colors.muted),
                  ),
                ),
              const SizedBox(height: 8),
              for (final r in due)
                RenewalRow(
                  leading: LogoTile.of(r.sub, size: 44),
                  title: r.sub.name,
                  subtitle: r.sub.cycle.label,
                  price: widget.store.currency.priceOf(r.sub),
                  muted: r.sub.reminders.isEmpty,
                  onTap: () {
                    Navigator.pop(sheet);
                    _edit(r.sub);
                  },
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  _edit(null, day);
                },
                child: const Text('Add another on this day'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A sheet from the bottom on a phone, a window in the middle on a computer.
  void _showPanel(Widget Function(BuildContext, double top) build) {
    if (isWide(context)) {
      showDialog<void>(
        context: context,
        builder: (d) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: build(d, 24),
          ),
        ),
      );
    } else {
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (d) => build(d, 0),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.store, widget.reminders]),
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final c = context.colors;
    final store = widget.store;
    final rows = _rows();
    final diff = _settled.compareTo(YearMonth.of(widget.today));
    final month = monthName(_settled.month);
    final caption = rows.isEmpty
        ? 'nothing ${diff < 0 ? 'renewed' : 'due'} in $month'
        : diff == 0
        ? 'left to pay in $month'
        : '${diff > 0 ? 'due' : 'renewed'} in $month';
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    _rowHeight = 62 * scale;

    final notices = _notices();
    Widget top(Widget start) => SizedBox(
      height: 52,
      child: Row(
        children: [
          Expanded(child: start),
          if (store.syncFailed)
            IconButton(
              tooltip: "Changes haven't synced. Try again",
              icon: const Icon(Icons.cloud_off_outlined),
              onPressed: store.sync,
            ),
          if (!isWide(context)) AddButton(onPressed: _edit),
        ],
      ),
    );
    final wide = isWide(context);
    final roomy = isRoomy(context);
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!wide) ...[
          top(const BrandName(size: 19)),
          const SizedBox(height: 4),
        ],
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RollingText(
                store.currency.format(sumMinor(rows)),
                style: TextStyle(
                  fontSize: roomy ? 76 : 58,
                  height: 1.06,
                  letterSpacing: roomy ? -3.4 : -2.6,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                // One leaves before the other arrives, so they never overlap.
                switchInCurve: const Interval(0.5, 1),
                switchOutCurve: const Interval(0.5, 1),
                layoutBuilder: (now, before) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...before, ?now],
                ),
                child: Text(
                  caption,
                  key: ValueKey(caption),
                  style: TextStyle(fontSize: 16, color: c.muted),
                ),
              ),
            ],
          ),
        ),
        if (!roomy) const SizedBox(height: 18),
        if (!roomy)
          FlipCalendar(
            month: _month,
            today: widget.today,
            renewalsFor: (m) => renewalsIn(store.items, m),
            bus: _bus,
            onMonth: (m) => setState(() => _month = m),
            onSettled: _settle,
            onDay: _openDay,
          ),
        SizedBox(height: roomy ? 24 : 14),
        ...notices,
      ],
    );

    Widget row(int i) => RenewalRow(
      leading: roomy
          ? LogoTile.of(rows[i].sub, size: 44)
          : SizedBox(
              width: 34 * scale,
              child: Text(
                '${rows[i].date.day}',
                style: TextStyle(
                  fontSize: 24,
                  letterSpacing: -0.8,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
      title: rows[i].sub.name,
      subtitle: roomy
          ? _whenLong(rows[i].date)
          : dayWord(rows[i].date, widget.today),
      price: store.currency.priceOf(rows[i].sub),
      muted: rows[i].sub.reminders.isEmpty,
      onTap: () => _edit(rows[i].sub),
    );

    final empty = _Empty(
      firstTime: store.items.isEmpty,
      month: month,
      onAdd: _edit,
      onAddSeveral: widget.onAddSeveral,
    );

    Widget list() => _FadedEdges(
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 20),
        itemExtent: _rowHeight,
        itemCount: rows.length,
        itemBuilder: (_, i) => row(i),
      ),
    );

    if (roomy) {
      final next = _settled.plus(1);
      final nextSum = sumMinor(renewalsIn(store.items, next));
      final after = [
        if (store.syncFailed)
          TextButton.icon(
            icon: const Icon(Icons.cloud_off_outlined),
            label: const Text('Not synced. Try again'),
            onPressed: store.sync,
          ),
        if (nextSum > 0)
          _NextMonth(
            name:
                '${monthName(next.month)}'
                '${next.year == widget.today.year ? '' : ' ${next.year}'}',
            sum: store.currency.format(nextSum),
            onTap: () => setState(() => _month = next),
          ),
      ];
      return Scaffold(
        body: LayoutBuilder(
          builder: (context, box) {
            // As tall as the window, but never too short to read.
            final height = (box.maxHeight - 48).clamp(560.0, 1100.0);
            return SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.fromLTRB(40, 14, 40, 34),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: pageWidth - 80),
                  child: SizedBox(
                    height: height,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: FlipCalendar(
                            height: height,
                            price: store.currency.priceOf,
                            month: _month,
                            today: widget.today,
                            renewalsFor: (m) => renewalsIn(store.items, m),
                            bus: _bus,
                            onMonth: (m) => setState(() => _month = m),
                            onSettled: _settle,
                            onDay: _openDay,
                          ),
                        ),
                        const SizedBox(width: 44),
                        SizedBox(
                          width: 330,
                          // With very large text everything scrolls together.
                          child: scale > 1.35
                              ? ListView(
                                  primary: false,
                                  children: [
                                    header,
                                    if (rows.isEmpty) empty,
                                    for (var i = 0; i < rows.length; i++)
                                      row(i),
                                    ...after,
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    header,
                                    Expanded(
                                      child: rows.isEmpty
                                          ? SingleChildScrollView(child: empty)
                                          : list(),
                                    ),
                                    ...after,
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    // The calendar on one side and the list on the other.
    if (wide) {
      return Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(36, 14, 36, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 40),
                        child: header,
                      ),
                    ),
                    const SizedBox(width: 48),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          top(PageTitle(month)),
                          const SizedBox(height: 14),
                          Expanded(
                            child: rows.isEmpty
                                ? SingleChildScrollView(child: empty)
                                : list(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, box) {
                // On short screens or with very large text, scroll everything
                // together so the list isn't squeezed to nothing.
                if (box.maxHeight < 500 + (180 + 80 * notices.length) * scale) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    children: [
                      header,
                      if (rows.isEmpty) empty,
                      for (var i = 0; i < rows.length; i++) row(i),
                    ],
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      Expanded(
                        child: rows.isEmpty
                            ? SingleChildScrollView(child: empty)
                            : list(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Only shown when something would otherwise go wrong without a word.
  List<Widget> _notices() {
    final store = widget.store;
    final wantsReminders = store.items.any((s) => s.reminders.isNotEmpty);
    final refused = store.refused;
    final lost = store.unreadable;
    return [
      if (!widget.reminders.allowed &&
          widget.reminders.style.on &&
          wantsReminders)
        _Notice(
          icon: Icons.notifications_off_outlined,
          text: 'Notifications are off, so reminders can’t reach you.',
          action: 'Turn on',
          onTap: widget.reminders.askPermission,
        ),
      if (lost > 0)
        _Notice(
          icon: Icons.warning_amber_rounded,
          text:
              '${lost == 1 ? 'One saved item' : '$lost saved items'} couldn’t '
              'be read. The rest are fine, and a copy is kept.',
          action: 'OK',
          onTap: store.dismissUnreadable,
        ),
      if (refused.isNotEmpty)
        _Notice(
          icon: Icons.cloud_off_outlined,
          text:
              '${refused.first.name} couldn’t be saved to your account. It is '
              'still on $thisDevice.',
          action: 'Check it',
          onTap: () => _edit(refused.first),
        ),
    ];
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Material(
        color: c.button,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 22, color: c.onButton),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: c.onButton,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FitWidth(
                  child: Text(
                    action,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.onButton,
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
}

/// What the following month comes to. Turns the page when chosen.
class _NextMonth extends StatelessWidget {
  const _NextMonth({
    required this.name,
    required this.sum,
    required this.onTap,
  });
  final String name;
  final String sum;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(fontSize: 16, color: c.muted),
                ),
              ),
              FitWidth(
                child: Text(
                  sum,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FadedEdges extends StatelessWidget {
  const _FadedEdges({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (r) {
      final e = (14 / r.height).clamp(0.0, 0.4);
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [
          Color(0x55000000),
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0, e * 0.6, 1 - e, 1],
      ).createShader(r);
    },
    child: child,
  );
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.firstTime,
    required this.month,
    required this.onAdd,
    required this.onAddSeveral,
  });
  final bool firstTime;
  final String month;
  final VoidCallback onAdd;
  final VoidCallback onAddSeveral;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            firstTime ? 'Add your first renewal' : 'Nothing left in $month',
            style: TextStyle(
              fontSize: 20,
              letterSpacing: -0.4,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            firstTime
                ? 'A subscription, a bill, or anything with a due date.'
                : 'Turn the page to see what comes next.',
            style: TextStyle(fontSize: 16, color: c.muted),
          ),
          if (firstTime) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAdd, child: const Text('Add a renewal')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onAddSeveral,
              child: const Text('Add several at once'),
            ),
          ],
        ],
      ),
    );
  }
}
