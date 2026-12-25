import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/standing.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../renewal_row.dart' show PriceOf;
import '../theme.dart';
import 'one_page.dart';
import 'parts.dart';
import 'pick_page.dart';

/// Everything, with the days left on each.
class AllPage extends StatefulWidget {
  const AllPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
  });
  final AppStore store;
  final Reminders reminders;
  final DateTime today;

  @override
  State<AllPage> createState() => _AllPageState();
}

class _AllPageState extends State<AllPage> with SingleTickerProviderStateMixin {
  /// Deals the numbers in, one row after another.
  late final _deal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    MediaQuery.disableAnimationsOf(context)
        ? _deal.value = 1
        : unawaited(_deal.forward());
  }

  @override
  void dispose() {
    _deal.dispose();
    super.dispose();
  }

  void _open(Widget page) => unawaited(
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page)),
  );

  void _add() => _open(
    PickPage(
      store: widget.store,
      reminders: widget.reminders,
      today: widget.today,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.store, widget.reminders]),
    builder: (context, _) {
      final board = Board(widget.store.items, widget.today);
      final waiting = board.asking.length;
      final sum = widget.store.currency.format(board.monthMinor);
      final rows = [...board.live, ...board.over];
      return DaysPage(
        trailing: PlusButton(onPressed: _add),
        children: [
          const BigTitle('Days until\nthey charge you'),
          const SizedBox(height: 12),
          Text(
            '$sum in the next 30 days. ${waiting == 0
                ? 'All sorted.'
                : waiting == 1
                ? '1 needs you.'
                : '$waiting need you.'}',
            style: const TextStyle(fontSize: 17, height: 1.35),
          ),
          const SizedBox(height: 12),
          ..._notices(),
          const SizedBox(height: 4),
          for (final (i, x) in rows.indexed)
            _Row(
              key: ValueKey(x.sub.id),
              item: x,
              price: widget.store.currency.priceOf(x.sub),
              deal: CurvedAnimation(
                parent: _deal,
                curve: i > 8
                    ? const Threshold(0)
                    : Interval(
                        0.06 + i * 0.055,
                        0.44 + i * 0.055,
                        curve: const Cubic(.3, 1.5, .5, 1),
                      ),
              ),
              onTap: () => _open(
                OnePage(
                  store: widget.store,
                  reminders: widget.reminders,
                  today: widget.today,
                  id: x.sub.id,
                ),
              ),
            ),
        ],
      );
    },
  );

  List<Widget> _notices() {
    final store = widget.store, lost = store.unreadable;
    final refused = store.refused;
    return [
      if (!widget.reminders.allowed &&
          widget.reminders.style.on &&
          store.items.any((s) => s.reminders.isNotEmpty))
        _Notice(
          text: 'Notifications are off, so reminders can’t reach you.',
          action: 'Turn on',
          onTap: widget.reminders.askPermission,
        ),
      if (lost > 0)
        _Notice(
          text:
              '${lost == 1 ? 'One saved item' : '$lost saved items'} couldn’t '
              'be read. The rest are fine, and a copy is kept.',
          action: 'OK',
          onTap: store.dismissUnreadable,
        ),
      if (refused.isNotEmpty)
        _Notice(
          text:
              '${refused.first.name} couldn’t be saved to your account. It is '
              'still on $thisDevice.',
          action: 'Check it',
          onTap: () => _open(
            OnePage(
              store: store,
              reminders: widget.reminders,
              today: widget.today,
              id: refused.first.id,
            ),
          ),
        ),
    ];
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.item,
    required this.price,
    required this.deal,
    required this.onTap,
  });
  final Standing item;
  final String price;
  final Animation<double> deal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors, x = item;
    final hot = x.asks, colour = hot ? c.red : c.ink;
    final days = !x.live
        ? null
        : x.days < 0
        ? 'Late'
        : x.days == 0
        ? 'Now'
        : '${x.days}';
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 78),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line, width: 1.5)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 70 * scale,
                child: Semantics(
                  label: days == null || x.days <= 0
                      ? days
                      : '${x.days} ${x.days == 1 ? 'day' : 'days'}',
                  excludeSemantics: true,
                  child: AnimatedBuilder(
                    animation: deal,
                    builder: (context, child) => Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 1 / 400)
                        ..rotateX((1 - deal.value) * 1.5708),
                      child: Opacity(
                        opacity: deal.value > 0 ? 1 : 0,
                        child: child,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: days == null
                          ? Tick(size: 36 * scale, color: c.ink)
                          : Text(
                              days,
                              textScaler: TextScaler.linear(scale),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: days.length > 2 ? 34 : 52,
                                height: 1,
                                fontWeight: FontWeight.w600,
                                letterSpacing: days.length > 2 ? -1.8 : -3.4,
                                color: colour,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ScaleTransition(
                scale: deal,
                child: ArtIcon(IconArt.item(x.sub), size: 38, color: colour),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      x.sub.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        decoration: x.sub.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      x.status,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: hot ? FontWeight.w600 : FontWeight.w400,
                        color: hot ? c.red : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.28,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    price,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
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

class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    required this.action,
    required this.onTap,
  });
  final String text, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.button,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text.rich(
              TextSpan(
                text: '$text ',
                children: [
                  TextSpan(
                    text: action,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
              style: TextStyle(fontSize: 16, height: 1.35, color: c.onButton),
            ),
          ),
        ),
      ),
    );
  }
}
