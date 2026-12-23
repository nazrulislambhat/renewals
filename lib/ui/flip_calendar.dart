import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/billing.dart';
import '../core/curl.dart';
import '../core/dates.dart';
import 'badge.dart';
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
  });

  final YearMonth month;
  final DateTime today;
  final List<Renewal> Function(YearMonth) renewalsFor;
  final PulseBus bus;

  /// The user asked for another month; the page starts turning.
  final ValueChanged<YearMonth> onMonth;

  /// The page has landed and no longer covers the total.
  final VoidCallback onSettled;
  final void Function(DateTime day, List<Renewal> renewals) onDay;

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

  // Two stacked layers. While turning back, the incoming month is painted
  // underneath for one frame so it can be captured.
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
    final shownKey = _top == shown ? _topKey : _underKey;
    _turn.stop();
    _disposeImages();

    if (MediaQuery.disableAnimationsOf(context)) {
      _top = target;
      _under = null;
      _settle(run);
      return;
    }
    if (target.compareTo(shown) > 0) {
      final image = _capture(shownKey, MediaQuery.devicePixelRatioOf(context));
      _top = target;
      _under = null;
      _start(run, image, forward: true);
    } else {
      _top = shown;
      _under = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || run != _run) return;
        final image = _capture(
          _underKey,
          MediaQuery.devicePixelRatioOf(context),
        );
        _start(run, image, forward: false, landing: target);
      });
    }
  }

  Future<void> _start(
    int run,
    ui.Image? image, {
    required bool forward,
    YearMonth? landing,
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
      if (landing != null) _top = landing;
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
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) _step(v < 0 ? 1 : -1);
      },
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Edges of the pages still to come.
            for (final i in [2, 1])
              Positioned.fill(
                left: _rim + i * 3,
                right: _rim + i * 3,
                top: 20,
                bottom: _rim - i * 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.paper,
                    borderRadius: BorderRadius.circular(_cardRadius),
                    border: Border.all(color: c.paperEdge),
                    boxShadow: [
                      if (i == 2)
                        const BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 18,
                          offset: Offset(0, 8),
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
                  painter: _SheetPainter(_turn, () => _sheet, () => _blank),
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
    );
  }
}

const _cardRadius = 18.0;

class _SheetPainter extends CustomPainter {
  _SheetPainter(this.turn, this.sheet, this.blank) : super(repaint: turn);

  final Animation<double> turn;
  final ui.Image? Function() sheet;
  final ui.Image? Function() blank;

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
    final strength = (1 - t) * 0.16;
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
    const count = 12, inset = 26.0;
    final gap = (size.width - inset * 2) / (count - 1);
    for (var i = 0; i < count; i++) {
      final x = inset + gap * i;
      canvas.drawCircle(
        Offset(x, size.height - 3),
        2.6,
        Paint()..color = colors.ink.withValues(alpha: 0.22),
      );
      final wire = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, size.height / 2 - 1),
          width: 4.5,
          height: size.height - 4,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(
        wire,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF7D7D84), Color(0xFFF2F2F4), Color(0xFF8A8A92)],
          ).createShader(wire.outerRect),
      );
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
  });

  final YearMonth month;
  final DateTime today;
  final List<Renewal> renewals;
  final PulseBus bus;
  final ValueChanged<int> onStep;
  final void Function(DateTime, List<Renewal>) onDay;

  /// False for the copy that only exists to be captured, so that it does not
  /// clash with the live page's tooltips and focus.
  final bool interactive;

  static const _gridHeight = 246.0;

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

    Widget arrow(IconData icon, String label, int by) => IconButton(
      onPressed: interactive ? () => onStep(by) : null,
      icon: Icon(icon, color: c.muted),
      tooltip: interactive ? label : null,
    );

    return Padding(
      padding: const EdgeInsets.all(_rim),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: BorderRadius.circular(_cardRadius),
          border: Border.all(color: c.paperEdge),
        ),
        // The page has a fixed height, so cap how far its text can grow. The
        // list below has no cap and shows the same information.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: monthName(month.month),
                          children: [
                            TextSpan(
                              text: ' ${month.year}',
                              style: TextStyle(
                                color: c.muted,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    arrow(Icons.chevron_left, 'Previous month', -1),
                    arrow(Icons.chevron_right, 'Next month', 1),
                  ],
                ),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final d in weekdayNames)
                        Expanded(
                          child: Text(
                            d.substring(0, 3),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            style: TextStyle(fontSize: 11, color: c.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: _gridHeight,
                  child: Column(
                    children: [
                      for (var w = 0; w < weeks; w++)
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var d = 0; d < 7; d++)
                                Expanded(
                                  child: _cell(
                                    context,
                                    start.add(Duration(days: w * 7 + d)),
                                    byDay,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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
            style: TextStyle(fontSize: 14, color: c.faint),
          ),
        ),
      );
    }
    final due = byDay[day] ?? const <Renewal>[];
    final isToday = day == today;
    final Widget face;
    if (due.isEmpty) {
      face = Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: isToday
            ? BoxDecoration(color: c.ink, shape: BoxShape.circle)
            : null,
        child: Text(
          '${day.day}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: isToday ? c.paper : c.ink,
          ),
        ),
      );
    } else {
      face = _DayBadge(
        day: day,
        renewals: due,
        paid: day.isBefore(today),
        isToday: isToday,
        bus: bus,
      );
    }
    final label = [
      fullDate(day),
      if (isToday) 'today',
      for (final r in due) r.sub.name,
      if (due.isEmpty) 'nothing due',
    ].join(', ');
    return Semantics(
      button: true,
      label: label,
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
    required this.paid,
    required this.isToday,
    required this.bus,
  });

  final DateTime day;
  final List<Renewal> renewals;
  final bool paid;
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
        width: 38,
        height: 34,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // A second tile peeks out when more than one thing is due.
            if (renewals.length > 1)
              Positioned(
                left: 6,
                top: 0,
                child: Transform.rotate(
                  angle: 0.16,
                  child: NameTile(
                    name: renewals[1].sub.name,
                    color: renewals[1].sub.color,
                    size: 27,
                  ),
                ),
              ),
            Positioned(
              left: 2,
              top: 1,
              child: Transform.rotate(
                angle: -0.08,
                child: NameTile(name: first.name, color: first.color, size: 28),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                decoration: BoxDecoration(
                  color: isToday ? c.ink : c.paper,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: c.paperEdge, width: 0.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (paid) Icon(Icons.check, size: 9, color: c.paid),
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        color: isToday ? c.paper : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
