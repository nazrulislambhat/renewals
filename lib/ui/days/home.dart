import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../auth/session.dart';
import '../../core/billing.dart';
import '../../core/config.dart';
import '../../core/standing.dart';
import '../../core/things.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../../services/updater.dart';
import '../brand_mark.dart';
import '../icon_art.dart';
import '../settings_page.dart';
import '../theme.dart';
import '../update_sheet.dart';
import 'all_page.dart';
import 'cancel_page.dart';
import 'flip_number.dart';
import 'motion.dart';
import 'parts.dart';
import 'pick_page.dart';
import 'words.dart';

const _red = Color(0xFFC5161D);
const _ink = Color(0xFF17181C);

/// The first screen on a phone: one payment, how many days are left, and what
/// to do about it.
class DaysHome extends StatefulWidget {
  const DaysHome({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
    required this.today,
    this.updater,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;
  final DateTime today;
  final Updater? updater;

  @override
  State<DaysHome> createState() => _DaysHomeState();
}

class _DaysHomeState extends State<DaysHome> with TickerProviderStateMixin {
  late final _icon = AnimationController(vsync: this);
  late final _lines = AnimationController(vsync: this);
  late final _sheet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  late final _pocket = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  final _iconKey = GlobalKey();
  final _pocketKey = GlobalKey();

  /// What is on the screen. Changes made while another page is on top wait
  /// here, so the person sees them happen when they come back.
  Board? _board;
  Standing? _shown;
  String _key = '';
  Moves _moves = Moves.still;
  FlipFrom? _flip;
  int _linesWait = 0;

  /// The colour of the sheet that lifts away when the screen changes colour.
  Color _old = _red;
  bool _busy = false;

  /// The payment a notification was about, which goes first.
  String? _focus;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
    widget.reminders.opened.addListener(_onOpened);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onOpened());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_board == null) _refresh(first: true);
  }

  @override
  void didUpdateWidget(DaysHome old) {
    super.didUpdateWidget(old);
    if (old.store != widget.store) {
      old.store.removeListener(_onStore);
      widget.store.addListener(_onStore);
    }
    // The app was left open past midnight.
    if (old.today != widget.today) _onStore();
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    widget.reminders.opened.removeListener(_onOpened);
    _icon.dispose();
    _lines.dispose();
    _sheet.dispose();
    _pocket.dispose();
    super.dispose();
  }

  void _onStore() {
    if (!mounted || _busy) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    setState(_refresh);
  }

  /// A reminder was tapped: show that payment, or how to cancel it.
  void _onOpened() {
    final o = widget.reminders.opened.value;
    if (!mounted || o == null) return;
    widget.reminders.opened.value = null;
    final s = widget.store.find(o.sub);
    if (s == null) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (o.cancel && !s.cancelled) {
      unawaited(_startCancelling(Standing(s, widget.today)));
    } else {
      _focus = s.id;
      _onStore();
    }
  }

  Standing? _pick(Board b) {
    for (final x in b.live) {
      if (x.sub.id == _focus && x.asks) return x;
    }
    return b.first;
  }

  Color _colourOf(Standing? x) => x == null || x.asks
      ? _red
      : Theme.of(context).brightness == Brightness.dark
      ? _ink
      : const Color(0xFFECEEEF);

  /// Takes in what is saved now, and moves if it is about something else.
  void _refresh({bool first = false, Color? cover}) {
    final board = Board(widget.store.items, widget.today);
    final was = _shown, wasColour = _board == null ? null : _colourOf(was);
    final now = _pick(board);
    final key = now == null
        ? ''
        : '${now.sub.id} ${now.sub.decision.name} ${isoDate(now.next!)} '
              '${now.days} ${now.asks}';
    _board = board;
    _shown = now;
    final moved = key != _key;
    _key = key;
    final old = cover ?? wasColour;
    final colour = _colourOf(now);
    if (!moved && cover == null) return;
    if (_still || now == null) {
      _moves = Moves.still;
      _flip = null;
      _icon.value = _lines.value = _sheet.value = 1;
      return;
    }
    final lift = old != null && old != colour;
    if (lift) {
      _old = old;
      _sheet.forward(from: 0);
    }
    final wait = lift ? 240 : 0;
    // The first look of the day turns yesterday's number into today's.
    final from = first
        ? (widget.store.firstLook(widget.today) ? now.days + 1 : null)
        : was?.days;
    final flips = from != null && from >= 0 && now.days > 0 && from != now.days;
    _flip = flips ? FlipFrom(from, wait: Duration(milliseconds: wait)) : null;
    final art = IconArt.item(now.sub);
    _moves = Moves.enter(art is ShapeArt ? art.id : '', wait: wait);
    _icon
      ..duration = _moves.length
      ..forward(from: 0);
    // A longer old number would run into the words, so they wait for it.
    _linesWait =
        wait + (flips && '$from'.length > '${now.days}'.length ? 900 : 160);
    _lines
      ..duration = Duration(milliseconds: _linesWait + 700)
      ..forward(from: 0);
  }

  /// Opens a page, and shows what changed once it closes.
  Future<void> _go(Route<Object?> route) async {
    final cover = await Navigator.of(context).push(route);
    if (!mounted) return;
    setState(() => _refresh(cover: cover is Color ? cover : null));
  }

  Route<Object?> _page(Widget page) => MaterialPageRoute(builder: (_) => page);

  Future<void> _all() => _go(
    _page(
      AllPage(
        store: widget.store,
        reminders: widget.reminders,
        today: widget.today,
      ),
    ),
  );

  Future<void> _add() => _go(
    _page(
      PickPage(
        store: widget.store,
        reminders: widget.reminders,
        today: widget.today,
      ),
    ),
  );

  Future<void> _settings() => _go(
    _page(
      SettingsPage(
        store: widget.store,
        session: widget.session,
        reminders: widget.reminders,
        today: widget.today,
        updater: widget.updater,
      ),
    ),
  );

  Future<void> _run(Moves m) {
    setState(() => _moves = m);
    _icon.duration = m.length;
    return _icon.forward(from: 0).orCancel.catchError((Object _) {});
  }

  /// Moves the icon out of the way, then does [then].
  Future<void> _leave({
    required bool pocket,
    required Future<void> Function() then,
  }) async {
    if (_busy) return;
    _busy = true;
    if (!_still) {
      if (pocket) {
        await _run(Moves.pocket(_toPocket()));
        unawaited(HapticFeedback.mediumImpact());
        if (mounted) unawaited(_pocket.forward(from: 0));
      } else {
        unawaited(HapticFeedback.lightImpact());
        await _run(Moves.fall);
      }
    }
    await then();
    _busy = false;
    _onStore();
  }

  /// How far the pocket is from the icon, for an icon 378 wide.
  Offset _toPocket() {
    final icon = _iconKey.currentContext?.findRenderObject() as RenderBox?;
    final pocket = _pocketKey.currentContext?.findRenderObject() as RenderBox?;
    if (icon == null || pocket == null) return const Offset(-160, -240);
    Offset middle(RenderBox b) => b.localToGlobal(b.size.center(Offset.zero));
    return (middle(pocket) - middle(icon)) * (378 / icon.size.width);
  }

  Future<void> _yes(Standing x) => _leave(
    pocket: !x.cancelling,
    then: () => x.cancelling
        ? _cancelled(x)
        : widget.store.decide(
            x.sub.id,
            x.sub.ask == Ask.pay ? Decision.paid : Decision.keep,
            x.next,
          ),
  );

  Future<void> _no(Standing x) {
    final tomorrow = widget.today.add(const Duration(days: 1));
    if (x.cancelling || x.sub.ask == Ask.pay) {
      return widget.store.decide(
        x.sub.id,
        x.cancelling ? Decision.cancelling : Decision.later,
        x.next,
        tomorrow,
      );
    }
    return _leave(pocket: false, then: () => _startCancelling(x));
  }

  Future<void> _startCancelling(Standing x) async {
    await startCancelling(widget.store, x);
    if (!mounted) return;
    final gone = await Navigator.of(
      context,
    ).push(cut<bool>(CancelPage(store: widget.store, item: x)));
    if (gone == true && mounted) {
      await _cancelled(x);
    } else if (mounted && !_busy) {
      setState(_refresh);
    }
  }

  Future<void> _cancelled(Standing x) async {
    await widget.store.decide(x.sub.id, Decision.cancelled, x.next);
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(cut<void>(GonePage(store: widget.store, item: x)));
    if (!mounted) return;
    _busy = false;
    setState(() => _refresh(cover: _ink));
  }

  @override
  Widget build(BuildContext context) => switch (widget.updater) {
    final u? => ListenableBuilder(
      listenable: u,
      builder: (context, _) => _screen(context, u),
    ),
    null => _screen(context, null),
  };

  Widget _screen(BuildContext context, Updater? updater) {
    final x = _shown;
    final bg = _colourOf(x);
    final fg = bg == _red || bg == _ink ? Colors.white : _ink;
    final banner = updater?.wantsBanner ?? false;
    return AnnotatedRegion(
      value: barsOn(bg),
      child: Scaffold(
        backgroundColor: bg,
        body: Column(
          children: [
            Expanded(
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SafeArea(
                      bottom: !banner,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: daysWidth,
                          ),
                          child: x == null
                              ? _empty(fg)
                              : LayoutBuilder(
                                  builder: (context, box) =>
                                      _next(x, box.biggest, bg, fg),
                                ),
                        ),
                      ),
                    ),
                    IgnorePointer(
                      child: SlideTransition(
                        position:
                            Tween(
                                  begin: Offset.zero,
                                  end: const Offset(0, -1.02),
                                )
                                .chain(
                                  CurveTween(curve: const Cubic(.7, 0, .2, 1)),
                                )
                                .animate(_sheet),
                        child: ColoredBox(color: _old),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (updater != null)
              ColoredBox(
                color: context.colors.paper,
                child: SafeArea(
                  top: false,
                  bottom: banner,
                  child: UpdateBanner(updater: updater),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _top(Color fg) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      IconButton(
        tooltip: 'Settings',
        onPressed: _settings,
        icon: ScaleTransition(
          scale: TweenSequence([
            TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22), weight: 1),
            TweenSequenceItem(tween: Tween(begin: 1.22, end: 0.96), weight: 1),
            TweenSequenceItem(tween: Tween(begin: 0.96, end: 1.0), weight: 1),
          ]).animate(_pocket),
          child: BrandMark(key: _pocketKey, size: 36, color: fg),
        ),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.store.syncFailed)
            IconButton(
              tooltip: "Changes haven't synced. Try again",
              icon: Icon(Icons.cloud_off_outlined, color: fg),
              onPressed: widget.store.sync,
            ),
          LineButton(
            'See all ${_board!.live.length}',
            onPressed: _all,
            color: fg,
          ),
        ],
      ),
    ],
  );

  Widget _next(Standing x, Size box, Color bg, Color fg) {
    // Sideways, the icon goes beside the words instead of above them.
    final sideways = box.width > box.height * 1.15;
    final short = (box.height / 800).clamp(0.66, 1.0);
    final words = _words(x, bg, fg, short);
    final top = Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 16, 0),
      child: _top(fg),
    );
    if (sideways) {
      return Row(
        children: [
          Expanded(child: _art(x, fg)),
          Expanded(
            child: Column(
              children: [
                top,
                Expanded(
                  child: SingleChildScrollView(reverse: true, child: words),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        top,
        Expanded(child: _art(x, fg)),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: box.height - 62),
          child: SingleChildScrollView(reverse: true, child: words),
        ),
      ],
    );
  }

  Widget _art(Standing x, Color fg) => LayoutBuilder(
    builder: (context, box) {
      final size = max(0.0, min(box.maxWidth - 12, box.maxHeight));
      if (size < 40) return const SizedBox();
      return Align(
        alignment: const Alignment(-1, 0.2),
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
          child: AnimatedBuilder(
            animation: _icon,
            builder: (context, child) {
              final pose = _moves.at(_icon.value);
              return Opacity(
                opacity: pose.opacity,
                child: Transform(
                  alignment: Alignment.center,
                  transform: pose.matrix(size),
                  child: child,
                ),
              );
            },
            child: SizedBox.square(
              key: _iconKey,
              dimension: size,
              child: ArtIcon(IconArt.item(x.sub), size: size, color: fg),
            ),
          ),
        ),
      );
    },
  );

  Widget _words(Standing x, Color bg, Color fg, double short) {
    final pay = x.sub.ask == Ask.pay;
    final after = _board!.after(x);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Headline(
            item: x,
            price: x.sub.amountMinor == 0
                ? null
                : widget.store.currency.format(x.sub.amountMinor),
            color: fg,
            plate: bg,
            scale: short,
            flip: _flip,
            lines: _lines,
            wait: _linesWait,
          ),
          const SizedBox(height: 18),
          Text(
            noteFor(x, widget.store.currency),
            style: TextStyle(fontSize: 18, height: 1.4, color: fg),
          ),
          SizedBox(height: 26 * short),
          if (x.asks)
            Row(
              children: [
                for (final (i, text) in [
                  x.cancelling
                      ? 'Not yet'
                      : pay
                      ? 'Later'
                      : 'Cancel',
                  x.cancelling
                      ? 'Yes'
                      : pay
                      ? 'Paid'
                      : 'Keep',
                ].indexed) ...[
                  if (i == 1) const SizedBox(width: 10),
                  Expanded(
                    child: MainButton(
                      text,
                      height: 108 * short,
                      size: 28,
                      radius: 30,
                      outline: i == 0 ? fg : null,
                      fill: Colors.white,
                      color: _red,
                      onPressed: () => unawaited(i == 0 ? _no(x) : _yes(x)),
                    ),
                  ),
                ],
              ],
            )
          else
            Container(
              padding: const EdgeInsets.only(top: 18),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: fg.withValues(alpha: 0.22),
                    width: 1.5,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      after == null
                          ? 'Nothing after that'
                          : 'Then ${after.sub.name}, ${inDays(after.days)}',
                      style: TextStyle(fontSize: 17, height: 1.35, color: fg),
                    ),
                  ),
                  const SizedBox(width: 12),
                  PlusButton(onPressed: _add, size: 60),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _empty(Color fg) => LayoutBuilder(
    builder: (context, box) {
      final short = (box.maxHeight / 800).clamp(0.5, 1.0);
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Transform.translate(
                    offset: const Offset(-12, 0),
                    child: IconButton(
                      tooltip: 'Settings',
                      onPressed: _settings,
                      icon: BrandMark(size: 36, color: fg),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        '?',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 400 * short,
                          height: 0.95,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                    DefaultTextStyle.merge(
                      style: TextStyle(color: fg),
                      child: const BigTitle(
                        'days until your next payment',
                        size: 46,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Add what you pay for. We’ll ask you before each one if '
                      'it’s still worth it.',
                      style: TextStyle(fontSize: 18, height: 1.4, color: fg),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MainButton(
                        'Add what I pay for',
                        fill: Colors.white,
                        color: _red,
                        onPressed: _add,
                      ),
                      if (Config.hasBackend && widget.session.isGuest)
                        LineButton(
                          'I already have an account',
                          color: fg,
                          onPressed: widget.session.goToSignIn,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// "3 days until Gym takes ₹1,499", with a number as big as fits.
class Headline extends StatelessWidget {
  const Headline({
    super.key,
    required this.item,
    required this.price,
    required this.color,
    required this.plate,
    required this.scale,
    required this.flip,
    required this.lines,
    required this.wait,
  });

  final Standing item;
  final String? price;
  final Color color, plate;
  final double scale;
  final FlipFrom? flip;
  final Animation<double> lines;

  /// Milliseconds before the first line comes up.
  final int wait;

  static TextStyle _style(double size, Color color) => TextStyle(
    fontFamily: 'Instrument Sans',
    fontFamilyFallback: const ['Rupee'],
    fontSize: size,
    height: 1.06,
    fontWeight: FontWeight.w600,
    letterSpacing: size * -0.04,
    color: color,
  );

  @override
  Widget build(BuildContext context) {
    final x = item, name = x.sub.name;
    final n = x.days.abs();
    final pay = x.sub.ask == Ask.pay;
    final days = n == 1 ? 'day' : 'days';
    final money = price;
    final rest = [
      pay
          ? '$name ${x.days < 0 ? 'was' : 'is'} due'
          : money == null
          ? '$name charges you'
          : '$name takes',
      ?money,
    ];
    final link = x.days < 0 ? 'since' : 'until';
    final beside = ['$days $link', ...rest];
    final sentence = rest.join(pay ? ', ' : ' ');
    // Never smaller than they chose, but not so big that it stops fitting.
    final want =
        32 *
        max(scale, 0.8) *
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.25);
    return Semantics(
      header: true,
      liveRegion: true,
      label: n == 0 ? '$sentence today' : '$n $days $link $sentence',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final size =
              scale *
              switch ('$n'.length) {
                1 => 180.0,
                2 => 164.0,
                _ => 128.0,
              };
          final number = FlipNumber.widthOf('$n', size);
          final room = box.maxWidth - number - 14;
          final probe = [for (final l in beside) _width(l)].reduce(max);
          final fits = min(want, 32 * room / probe);
          if (n > 0 && fits >= 24) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FlipNumber(
                  value: n,
                  size: size,
                  color: color,
                  plate: plate,
                  flip: flip,
                ),
                const SizedBox(width: 14),
                Expanded(child: _rising(beside, fits)),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (n == 0)
                Text(
                  'Today',
                  textScaler: TextScaler.noScaling,
                  style: _style(116 * scale, color),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FlipNumber(
                      value: n,
                      size: 104 * scale,
                      color: color,
                      plate: plate,
                      flip: flip,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      days,
                      textScaler: TextScaler.noScaling,
                      style: _style(52 * scale, color).copyWith(height: 0.9),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              _rising([n == 0 ? sentence : '$link $sentence'], want, 3),
            ],
          );
        },
      ),
    );
  }

  double _width(String text) {
    final p = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(text: text, style: _style(32, color)),
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  /// Lines of text that come up one after another.
  Widget _rising(List<String> texts, double size, [int max = 1]) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, text) in texts.indexed)
        ClipRect(
          clipper: const _LineClip(),
          child: AnimatedBuilder(
            animation: lines,
            builder: (context, child) {
              final all = wait + 700;
              final t = Interval(
                (wait + i * 70) / all,
                ((wait + i * 70 + 420) / all).clamp(0, 1),
                curve: const Cubic(.2, .8, .2, 1),
              ).transform(lines.value);
              return FractionalTranslation(
                translation: Offset(0, 1.15 * (1 - t)),
                child: child,
              );
            },
            child: Text(
              text,
              maxLines: max,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: _style(size, color),
            ),
          ),
        ),
    ],
  );
}

/// Hides a line until it comes up, without cutting its edges.
class _LineClip extends CustomClipper<Rect> {
  const _LineClip();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-4, -size.height * 0.1, size.width + 8, size.height * 1.12);

  @override
  bool shouldReclip(_LineClip old) => false;
}
