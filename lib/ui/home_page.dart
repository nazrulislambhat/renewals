import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../core/billing.dart';
import '../core/dates.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'badge.dart';
import 'brand_mark.dart';
import 'editor_page.dart';
import 'flip_calendar.dart';
import 'rolling_text.dart';
import 'settings_page.dart';
import 'theme.dart';

enum _Sort {
  date('By date'),
  price('By price'),
  name('By name');

  const _Sort(this.label);
  final String label;
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
    required this.today,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;
  final DateTime today;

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
  _Sort _sort = _Sort.date;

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
    final rows = current
        ? all.where((r) => !r.date.isBefore(widget.today)).toList()
        : all;
    switch (_sort) {
      case _Sort.date:
        break;
      case _Sort.price:
        rows.sort((a, b) => b.sub.amountMinor.compareTo(a.sub.amountMinor));
      case _Sort.name:
        rows.sort(
          (a, b) =>
              a.sub.name.toLowerCase().compareTo(b.sub.name.toLowerCase()),
        );
    }
    return rows;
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

  Future<void> _edit([Subscription? s, DateTime? on]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => EditorPage(
          store: widget.store,
          reminders: widget.reminders,
          today: widget.today,
          existing: s,
          startDate: on,
        ),
      ),
    );
  }

  void _openDay(DateTime day, List<Renewal> due) {
    if (due.isEmpty) {
      _edit(null, day);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                friendlyDate(day, widget.today),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              for (final r in due)
                _RenewalRow(
                  renewal: r,
                  subtitle: r.sub.cycle.label,
                  price: widget.store.currency.format(r.sub.amountMinor),
                  onTap: () {
                    Navigator.pop(sheet);
                    _edit(r.sub);
                  },
                ),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(sheet);
                  _edit(null, day);
                },
                icon: const Icon(Icons.add),
                label: const Text('Add another on this day'),
              ),
            ],
          ),
        ),
      ),
    );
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
    final caption = diff == 0
        ? 'Remaining this month'
        : '${diff > 0 ? 'Due' : 'Renewed'} in ${monthName(_settled.month)}';
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    _rowHeight = 64 * scale;

    final header = Column(
      children: [
        Semantics(
          liveRegion: true,
          child: Column(
            children: [
              const SizedBox(height: 4),
              RollingText(
                store.currency.format(sumMinor(rows)),
                style: TextStyle(
                  fontSize: 44,
                  height: 1.2,
                  letterSpacing: -1,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                // One leaves before the other arrives, so they never overlap.
                switchInCurve: const Interval(0.5, 1),
                switchOutCurve: const Interval(0.5, 1),
                child: Text(
                  caption,
                  key: ValueKey(caption),
                  style: TextStyle(fontSize: 14, color: c.muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FlipCalendar(
          month: _month,
          today: widget.today,
          renewalsFor: (m) => renewalsIn(store.items, m),
          bus: _bus,
          onMonth: (m) => setState(() => _month = m),
          onSettled: _settle,
          onDay: _openDay,
        ),
        _banner(context),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  diff < 0 ? 'Renewed' : 'Upcoming',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
              ),
              PopupMenuButton<_Sort>(
                tooltip: 'Sort the list',
                initialValue: _sort,
                onSelected: (s) => setState(() => _sort = s),
                itemBuilder: (_) => [
                  for (final s in _Sort.values)
                    PopupMenuItem(value: s, child: Text(s.label)),
                ],
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: c.chip,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _sort.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: c.ink,
                          ),
                        ),
                        Icon(Icons.expand_more, size: 18, color: c.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    Widget row(int i) => _RenewalRow(
      renewal: rows[i],
      subtitle: friendlyDate(rows[i].date, widget.today),
      price: store.currency.format(rows[i].sub.amountMinor),
      onTap: () => _edit(rows[i].sub),
    );

    final empty = _Empty(
      firstTime: store.items.isEmpty,
      month: monthName(_settled.month),
      onAdd: _edit,
    );

    return Scaffold(
      appBar: AppBar(
        title: const BrandName(size: 23),
        leading: IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => SettingsPage(
                store: store,
                session: widget.session,
                reminders: widget.reminders,
              ),
            ),
          ),
        ),
        actions: [
          if (store.syncFailed)
            IconButton(
              tooltip: "Changes haven't synced. Try again",
              icon: const Icon(Icons.cloud_off_outlined),
              onPressed: store.sync,
            ),
          IconButton(
            tooltip: 'Add a renewal',
            icon: const Icon(Icons.add),
            onPressed: _edit,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, box) {
                // On short screens or with very large text, scroll everything
                // together so the list isn't squeezed to nothing.
                if (box.maxHeight < 500 + 170 * scale) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      header,
                      if (rows.isEmpty) empty,
                      for (var i = 0; i < rows.length; i++) row(i),
                    ],
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      header,
                      Expanded(
                        child: rows.isEmpty
                            ? SingleChildScrollView(child: empty)
                            : _FadedEdges(
                                child: ListView.builder(
                                  controller: _scroll,
                                  padding: const EdgeInsets.only(bottom: 20),
                                  itemExtent: _rowHeight,
                                  itemCount: rows.length,
                                  itemBuilder: (_, i) => row(i),
                                ),
                              ),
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

  /// Only shown when something set on this screen would silently not work.
  Widget _banner(BuildContext context) {
    final wantsReminders = widget.store.items.any(
      (s) => s.reminders.isNotEmpty,
    );
    if (widget.reminders.allowed || !wantsReminders) {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: c.chip,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.reminders.askPermission,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.notifications_off_outlined, size: 20, color: c.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Notifications are off, so reminders can’t reach you.',
                    style: TextStyle(fontSize: 13, color: c.ink),
                  ),
                ),
                const Text(
                  'Turn on',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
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

class _RenewalRow extends StatelessWidget {
  const _RenewalRow({
    required this.renewal,
    required this.subtitle,
    required this.price,
    required this.onTap,
  });

  final Renewal renewal;
  final String subtitle;
  final String price;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = renewal.sub;
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              LogoTile.of(s, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (s.reminders.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.notifications_off_outlined,
                    size: 16,
                    color: c.muted,
                    semanticLabel: 'No reminders',
                  ),
                ),
              if (s.amountMinor > 0)
                Text(
                  price,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.firstTime,
    required this.month,
    required this.onAdd,
  });
  final bool firstTime;
  final String month;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        Text(
          firstTime
              ? 'Add a subscription, bill or anything with a due date.'
              : 'Nothing left to renew in $month.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: context.colors.muted),
        ),
        const SizedBox(height: 12),
        if (firstTime)
          FilledButton(onPressed: onAdd, child: const Text('Add your first')),
      ],
    ),
  );
}
