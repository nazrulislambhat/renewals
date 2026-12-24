import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/billing.dart';
import '../core/curl.dart';
import '../core/dates.dart';
import 'badge.dart';
import 'line_icon.dart';
import 'theme.dart';

/// Desk calendar whose pages curl over the binding.
class FlipCalendar extends StatefulWidget {
  const FlipCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.renewalsFor,
    required this.bus,
    required this.onMonth,
    required this.onSettled,
    required this.onDay,
    this.height,
    this.price,
  });

  /// Set on computers: a wall calendar this tall, with names and prices.
  final double? height;

  final YearMonth month;
  final DateTime today;
  final List<Renewal> Function(YearMonth) renewalsFor;
  final PulseBus bus;

  /// The user asked for another month; the page starts turning.
  final ValueChanged<YearMonth> onMonth;

  /// The page has landed and no longer covers the total.
  final VoidCallback onSettled;
  final void Function(DateTime day, List<Renewal> renewals) onDay;

  /// How the wall calendar writes a price. Empty when there is none.
  final String Function(Subscription)? price;

  @override
  State<FlipCalendar> createState() => _FlipCalendarState();
}

/// Transparent rim in the captured page, so its edges stay smooth when bent.
const _rim = 2.0;

class _FlipCalendarState extends State<FlipCalendar>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  // Two stacked layers. The incoming month is painted underneath first, so
  // either page can be captured and its pictures are ready.
  final _topKey = GlobalKey();
  final _underKey = GlobalKey();
  late YearMonth _top = widget.month;
  YearMonth? _under;

  ui.Image? _sheet;
  ui.Image? _blank;
  int _run = 0;

  @override
  void didUpdateWidget(FlipCalendar old) {
    super.didUpdateWidget(old);
    if (widget.month != old.month) _go(old.month, widget.month);
  }

  @override
  void dispose() {
    _run++;
    _disposeImages();
    _turn.dispose();
    super.dispose();
  }

  void _disposeImages() {
    _sheet?.dispose();
    _blank?.dispose();
    _sheet = _blank = null;
  }

  ui.Image? _capture(GlobalKey key, double dpr) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary || !box.hasSize) return null;
    try {
      return box.toImageSync(pixelRatio: dpr);
    } catch (e) {
      // Not painted yet (very fast taps). The month still changes, just flat.
      debugPrint('Skipping page turn: $e');
      return null;
    }
  }

  /// The blank reverse of the page, same shape as the front.
  ui.Image _makeBlank(Size size, double dpr, Color color) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(dpr);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(_rim),
        const Radius.circular(_cardRadius),
      ),
      Paint()..color = color,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (size.width * dpr).ceil(),
      (size.height * dpr).ceil(),
    );
    picture.dispose();
    return image;
  }

  void _go(YearMonth shown, YearMonth target) {
    // A tap mid-turn lands the current page at once and starts the next.
    final run = ++_run;
    _turn.stop();
    _disposeImages();

    if (MediaQuery.disableAnimationsOf(context)) {
      _top = target;
      _under = null;
      _settle(run);
      return;
    }
    final forward = target.compareTo(shown) > 0;
    _top = shown;
    _under = target;
    // Capture once this frame is painted: the tap's own ripple may still be
    // waiting to draw, and a page can't be captured until it has.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || run != _run) return;
      final image = _capture(
        forward ? _topKey : _underKey,
        MediaQuery.devicePixelRatioOf(context),
      );
      if (forward) {
        setState(() {
          _top = target;
          _under = null;
        });
      }
      _start(run, image, forward: forward, landing: target);
    });
  }

  Future<void> _start(
    int run,
    ui.Image? image, {
    required bool forward,
    required YearMonth landing,
  }) async {
    if (image != null) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      _sheet = image;
      _blank = _makeBlank(
        Size(image.width / dpr, image.height / dpr),
        dpr,
        context.colors.paperBack,
      );
      try {
        if (forward) {
          await _turn.forward(from: 0).orCancel;
        } else {
          await _turn.reverse(from: 1).orCancel;
        }
      } on TickerCanceled {
        // A newer turn took over, or the screen closed.
      }
    }
    if (!mounted || run != _run) return;
    setState(() {
      _top = landing;
      _under = null;
      _disposeImages();
    });
    _settle(run);
  }

  void _settle(int run) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && run == _run) widget.onSettled();
    });
  }

  void _step(int by) => widget.onMonth(widget.month.plus(by));

  Widget _page(YearMonth m, {required bool interactive}) => _MonthPage(
    wall: widget.height != null,
    price: widget.price,
    month: m,
    today: widget.today,
    renewals: widget.renewalsFor(m),
    bus: widget.bus,
    onStep: _step,
    onDay: widget.onDay,
    interactive: interactive,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final under = _under;
    return SizedBox(
      height: widget.height,
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() > 200) _step(v < 0 ? 1 : -1);
        },
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Edges of the pages still to come.
              for (final i in [2, 1])
                Positioned.fill(
                  left: _rim + i * 5,
                  right: _rim + i * 5,
                  top: 20,
                  bottom: _rim - i * 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: i == 1 ? c.stack : c.stackEnd,
                      borderRadius: BorderRadius.circular(_cardRadius),
                      boxShadow: [
                        if (i == 2)
                          BoxShadow(
                            color: Colors.black.withValues(alpha: c.lift),
                            blurRadius: 34,
                            spreadRadius: -8,
                            offset: const Offset(0, 18),
                          ),
                      ],
                    ),
                  ),
                ),
              if (under != null)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      key: _underKey,
                      child: _page(under, interactive: false),
                    ),
                  ),
                ),
              RepaintBoundary(
                key: _topKey,
                child: _page(_top, interactive: true),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: -8,
                height: 20,
                child: IgnorePointer(
                  child: CustomPaint(painter: _RingsPainter(c)),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SheetPainter(
                      _turn,
                      () => _sheet,
                      () => _blank,
                      c.shadow,
                    ),
                  ),
                ),
              ),
              // Once the sheet hangs behind the binding, the rings are in front.
              Positioned(
                left: 0,
                right: 0,
                top: -8,
                height: 20,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RingsPainter(c, over: _turn, sheet: () => _sheet),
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

const _cardRadius = 22.0;

class _SheetPainter extends CustomPainter {
  _SheetPainter(this.turn, this.sheet, this.blank, this.shadow)
    : super(repaint: turn);

  final Animation<double> turn;
  final ui.Image? Function() sheet;
  final ui.Image? Function() blank;
  final double shadow;

  static final _identity = Matrix4.identity().storage;

  @override
  void paint(Canvas canvas, Size size) {
    final front = sheet(), back = blank();
    if (front == null || back == null) return;
    final t = turn.value;
    final mesh = CurlMesh(
      size.width,
      size.height,
      t,
      textureScale: front.width / size.width,
    );

    // Shadow the lifted page casts on the one below.
    final strength = (1 - t) * shadow;
    if (strength > 0.005 && mesh.foldLeft < size.height + 40) {
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(_rim),
          const Radius.circular(_cardRadius),
        ),
      );
      final path = Path()
        ..moveTo(0, mesh.foldLeft - 30)
        ..lineTo(size.width, mesh.foldRight - 30)
        ..lineTo(size.width, mesh.foldRight + 14)
        ..lineTo(0, mesh.foldLeft + 14)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black.withValues(alpha: strength)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      canvas.restore();
    }

    void draw(ui.Image image, Uint16List indices) {
      if (indices.isEmpty) return;
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        mesh.positions,
        textureCoordinates: mesh.texture,
        colors: mesh.colors,
        indices: indices,
      );
      canvas.drawVertices(
        vertices,
        BlendMode.modulate,
        Paint()
          ..shader = ImageShader(
            image,
            TileMode.clamp,
            TileMode.clamp,
            _identity,
            filterQuality: FilterQuality.medium,
          ),
      );
      vertices.dispose();
    }

    draw(front, mesh.front);
    draw(back, mesh.back);
  }

  @override
  bool shouldRepaint(_SheetPainter old) => true;
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.colors, {this.over, this.sheet}) : super(repaint: over);
  final AppColors colors;

  /// Set for the copy above the turning sheet, which shows only near the end.
  final Animation<double>? over;
  final ui.Image? Function()? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final turn = over;
    if (turn != null && (sheet?.call() == null || turn.value < 0.76)) return;
    // More rings on a wider page, about as far apart.
    const inset = 36.0;
    final count = size.width < 600 ? 11 : 15;
    final gap = (size.width - inset * 2) / (count - 1);
    for (var i = 0; i < count; i++) {
      final x = inset + gap * i;
      final wire = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, size.height / 2 - 1),
          width: 5,
          height: size.height - 4,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(wire, Paint()..color = colors.ring);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => over != null || old.colors != colors;
}

class _MonthPage extends StatelessWidget {
  const _MonthPage({
    required this.month,
    required this.today,
    required this.renewals,
    required this.bus,
    required this.onStep,
    required this.onDay,
    required this.interactive,
    required this.wall,
    required this.price,
  });

  /// Fills its box, with room for names and prices on the days.
  final bool wall;
  final String Function(Subscription)? price;

  final YearMonth month;
  final DateTime today;
  final List<Renewal> renewals;
  final PulseBus bus;
  final ValueChanged<int> onStep;
  final void Function(DateTime, List<Renewal>) onDay;

  /// False for the copy that only exists to be captured, so that it does not
  /// clash with the live page's tooltips and focus.
  final bool interactive;

  static const _gridHeight = 250.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final byDay = <DateTime, List<Renewal>>{};
    for (final r in renewals) {
      byDay.putIfAbsent(r.date, () => []).add(r);
    }
    final lead = month.first.weekday - 1;
    final weeks = ((lead + month.last.day) / 7).ceil();
    final start = month.first.subtract(Duration(days: lead));

    Widget arrow(Line icon, String label, int by) => IconButton(
      onPressed: interactive ? () => onStep(by) : null,
      icon: LineIcon(icon, size: 22, width: 2.2, color: c.ink),
      tooltip: interactive ? label : null,
      style: wall
          ? IconButton.styleFrom(
              backgroundColor: c.background,
              disabledBackgroundColor: c.background,
              fixedSize: const Size.square(44),
            )
          : null,
    );
    final now = YearMonth.of(today);

    final grid = Column(
      children: [
        for (var w = 0; w < weeks; w++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(
                    child: (wall ? _wallCell : _cell)(
                      context,
                      start.add(Duration(days: w * 7 + d)),
                      byDay,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(_rim),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: BorderRadius.circular(_cardRadius),
          border: Border.all(color: c.pageBorder),
        ),
        // The page has a fixed height, so cap how far its text can grow. The
        // list beside it has no cap and shows the same information.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: Padding(
            padding: wall
                ? const EdgeInsets.fromLTRB(20, 26, 20, 10)
                : const EdgeInsets.fromLTRB(10, 18, 10, 12),
            child: Column(
              mainAxisSize: wall ? MainAxisSize.max : MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(width: wall ? 10 : 11),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: monthName(month.month),
                          children: [
                            TextSpan(
                              text: month.year == today.year && !wall
                                  ? ''
                                  : '${wall ? '  ' : ' '}${month.year}',
                              style: TextStyle(
                                fontSize: wall ? 20 : null,
                                letterSpacing: wall ? -0.4 : null,
                                color: c.muted,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: wall ? 42 : 20,
                          height: wall ? 1.1 : null,
                          letterSpacing: wall ? -2 : -0.4,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    if (wall) ...[
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: c.background,
                          disabledBackgroundColor: c.background,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: !interactive || month == now
                            ? null
                            : () => onStep(
                                (now.year - month.year) * 12 +
                                    now.month -
                                    month.month,
                              ),
                        child: const Text('Today'),
                      ),
                      const SizedBox(width: 6),
                    ],
                    arrow(Line.back, 'Previous month', -1),
                    if (wall) const SizedBox(width: 6),
                    arrow(Line.next, 'Next month', 1),
                    if (wall) const SizedBox(width: 8),
                  ],
                ),
                if (wall) const SizedBox(height: 14),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final (i, d) in weekdayNames.indexed)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(left: wall ? 13 : 0),
                            child: Text(
                              wall ? d : d.substring(0, 1),
                              textAlign: wall
                                  ? TextAlign.start
                                  : TextAlign.center,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              style: TextStyle(
                                fontSize: wall ? 14 : 12,
                                fontWeight: wall
                                    ? FontWeight.w500
                                    : FontWeight.w600,
                                color: i == 6 ? c.red : c.muted,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: wall ? 8 : 4),
                if (wall)
                  Expanded(child: grid)
                else
                  SizedBox(height: _gridHeight, child: grid),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _label(DateTime day, List<Renewal> due) => [
    fullDate(day),
    if (day == today) 'today',
    for (final r in due) r.sub.name,
    if (due.isEmpty) 'nothing due',
  ].join(', ');

  /// A day on the wall calendar: the date, the logo, and below them the name
  /// and price for as long as there is room.
  Widget _wallCell(
    BuildContext context,
    DateTime day,
    Map<DateTime, List<Renewal>> byDay,
  ) {
    final c = context.colors;
    final inMonth = day.month == month.month;
    final due = inMonth ? byDay[day] ?? const <Renewal>[] : const <Renewal>[];
    final isToday = day == today;
    final past = day.isBefore(today);
    final date = Container(
      constraints: const BoxConstraints(minWidth: 32),
      height: 32,
      alignment: Alignment.center,
      decoration: isToday && inMonth
          ? BoxDecoration(color: c.accent, shape: BoxShape.circle)
          : null,
      child: Text(
        '${day.day}',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: !inMonth
              ? c.faint
              : isToday
              ? c.onAccent
              : day.weekday == DateTime.sunday
              ? c.red
              : c.ink,
        ),
      ),
    );
    final cell = Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.fromLTRB(5, 7, 14, 6),
      child: LayoutBuilder(
        builder: (context, box) {
          final line = MediaQuery.textScalerOf(context).scale(14) * 1.3;
          final tile = (box.maxHeight - line - 6).clamp(24.0, 40.0);
          final below = box.maxHeight - (tile > 32 ? tile : 32) - 2;
          final lines = (below / line).floor().clamp(0, 2);
          final style = TextStyle(
            fontSize: 14,
            height: 1.3,
            color: past ? c.muted : c.ink,
          );
          final one = due.length == 1;
          final cost = one ? price?.call(due.first.sub) ?? '' : '';
          final more = due.length - (lines == 1 ? 1 : 2);
          final said = [
            if (lines == 1 && due.length > 1)
              '${due.length} due'
            else if (due.isNotEmpty)
              due.first.sub.name,
            if (one) cost,
            if (due.length == 2) due[1].sub.name,
            if (due.length > 2) 'and ${more + 1} more',
          ].where((s) => s.isNotEmpty).take(lines).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  date,
                  const SizedBox(width: 2),
                  if (due.isNotEmpty)
                    Expanded(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Pulse(
                          bus: bus,
                          pulseKeys: {for (final r in due) r.key},
                          child: Opacity(
                            opacity: past ? 0.6 : 1,
                            child: _tiles(context, due, tile),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              for (final (i, s) in said.indexed)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    s,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: i == 0 || !one
                        ? style.copyWith(fontWeight: FontWeight.w600)
                        : style,
                  ),
                ),
            ],
          );
        },
      ),
    );
    if (!inMonth) return ExcludeSemantics(child: cell);
    return Semantics(
      button: true,
      label: _label(day, due),
      excludeSemantics: true,
      onTap: interactive ? () => onDay(day, due) : null,
      child: InkWell(
        onTap: interactive ? () => onDay(day, due) : null,
        child: cell,
      ),
    );
  }

  /// One logo, or two overlapping when the cell is wide enough.
  Widget _tiles(BuildContext context, List<Renewal> due, double size) =>
      LayoutBuilder(
        builder: (context, box) {
          final first = LogoTile.of(due.first.sub, size: size);
          if (due.length == 1 || box.maxWidth < size * 1.5) return first;
          return SizedBox(
            width: size * 1.5,
            height: size,
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  child: LogoTile.of(due[1].sub, size: size),
                ),
                Positioned(
                  left: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(size * 0.26),
                      border: Border.all(
                        color: context.colors.paper,
                        width: 2,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      ),
                    ),
                    child: first,
                  ),
                ),
              ],
            ),
          );
        },
      );

  Widget _cell(
    BuildContext context,
    DateTime day,
    Map<DateTime, List<Renewal>> byDay,
  ) {
    final c = context.colors;
    final inMonth = day.month == month.month;
    if (!inMonth) {
      return ExcludeSemantics(
        child: Center(
          child: Text(
            '${day.day}',
            style: TextStyle(fontSize: 16, color: c.faint),
          ),
        ),
      );
    }
    final due = byDay[day] ?? const <Renewal>[];
    final isToday = day == today;
    final Widget face;
    if (due.isEmpty) {
      face = Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: isToday
            ? BoxDecoration(color: c.accent, shape: BoxShape.circle)
            : null,
        child: Text(
          '${day.day}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: isToday
                ? c.onAccent
                : day.weekday == DateTime.sunday
                ? c.red
                : c.ink,
          ),
        ),
      );
    } else {
      face = _DayBadge(
        day: day,
        renewals: due,
        past: day.isBefore(today),
        isToday: isToday,
        bus: bus,
      );
    }
    return Semantics(
      button: true,
      label: _label(day, due),
      excludeSemantics: true,
      onTap: interactive ? () => onDay(day, due) : null,
      child: InkResponse(
        onTap: interactive ? () => onDay(day, due) : null,
        radius: 24,
        child: Center(child: face),
      ),
    );
  }
}

class _DayBadge extends StatelessWidget {
  const _DayBadge({
    required this.day,
    required this.renewals,
    required this.past,
    required this.isToday,
    required this.bus,
  });

  final DateTime day;
  final List<Renewal> renewals;
  final bool past;
  final bool isToday;
  final PulseBus bus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = renewals.first.sub;
    return Pulse(
      bus: bus,
      pulseKeys: {for (final r in renewals) r.key},
      child: SizedBox(
        width: 44,
        height: 41,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Past ones fade; the date stays readable.
            Positioned.fill(
              child: Opacity(
                opacity: past ? 0.45 : 1,
                child: Stack(
                  children: [
                    // A second tile peeks out when more than one thing is due.
                    if (renewals.length > 1)
                      Positioned(
                        left: 12,
                        top: 0,
                        child: LogoTile.of(renewals[1].sub, size: 30),
                      ),
                    Positioned(
                      left: renewals.length > 1 ? 1 : 4,
                      top: renewals.length > 1 ? 5 : 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          border: renewals.length > 1
                              ? Border.all(
                                  color: c.paper,
                                  width: 1.5,
                                  strokeAlign: BorderSide.strokeAlignOutside,
                                )
                              : null,
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x3316181A),
                              blurRadius: 6,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: LogoTile.of(
                          first,
                          size: renewals.length > 1 ? 34 : 36,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                constraints: const BoxConstraints(minWidth: 17),
                height: 17,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: isToday ? c.accent : c.button,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '${day.day}',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: isToday ? c.onAccent : c.onButton,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
