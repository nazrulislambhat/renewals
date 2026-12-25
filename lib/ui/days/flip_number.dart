import 'dart:math';

import 'package:flutter/material.dart';

/// Turn from [from] to the number shown, after [wait]. A new object plays once.
class FlipFrom {
  const FlipFrom(this.from, {this.wait = Duration.zero});
  final int from;
  final Duration wait;
}

/// A number that turns like a railway station board, through a few others on
/// the way.
class FlipNumber extends StatefulWidget {
  const FlipNumber({
    super.key,
    required this.value,
    required this.size,
    required this.color,
    required this.plate,
    this.flip,
  });

  final int value;
  final double size;
  final Color color;

  /// The colour behind it, which the flaps are cut from.
  final Color plate;
  final FlipFrom? flip;

  static TextStyle style(double size, Color color) => TextStyle(
    fontFamily: 'Instrument Sans',
    fontSize: size,
    height: 1,
    // Puts the middle of the digits on the hinge.
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: FontWeight.w600,
    letterSpacing: size * -0.075,
    color: color,
  );

  static double widthOf(String text, double size) {
    final p = _layout(text, size, Colors.black);
    final w = p.width;
    p.dispose();
    return w;
  }

  static TextPainter _layout(String text, double size, Color color) =>
      TextPainter(
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        text: TextSpan(text: text, style: style(size, color)),
      )..layout();

  @override
  State<FlipNumber> createState() => _FlipNumberState();
}

class _FlipNumberState extends State<FlipNumber>
    with SingleTickerProviderStateMixin {
  late final _play = AnimationController(vsync: this);

  /// The numbers on the way, or empty when nothing is moving.
  List<int> _steps = const [];
  int _waitMs = 0;

  static const _quick = 170, _lastDown = 190, _lastUp = 340;

  @override
  void initState() {
    super.initState();
    _play.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _steps = const []);
    });
    _start(widget.flip);
  }

  @override
  void didUpdateWidget(FlipNumber old) {
    super.didUpdateWidget(old);
    if (widget.flip != old.flip) _start(widget.flip);
  }

  void _start(FlipFrom? flip) {
    _play.stop();
    _steps = const [];
    if (flip == null || flip.from == widget.value) return;
    final from = flip.from, to = widget.value;
    final n = min(5, (to - from).abs());
    _steps = [
      from,
      for (var i = 1; i <= n; i++) (from + (to - from) * i / n).round(),
    ];
    _waitMs = flip.wait.inMilliseconds;
    _play
      ..duration = Duration(
        milliseconds: _waitMs + _quick * (n - 1) + _lastDown + _lastUp,
      )
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(
      FlipNumber.widthOf('${widget.value}', widget.size),
      widget.size * 0.78,
    ),
    painter: _FlipPainter(this),
  );

  /// The number leaving, the one arriving, and how far the flap has turned:
  /// 0 to 1 while it falls, 1 to 2 while the next one lands.
  (int, int, double) get _now {
    if (_steps.isEmpty) return (widget.value, widget.value, 0);
    var ms = _play.value * _play.duration!.inMilliseconds - _waitMs;
    if (ms <= 0) return (_steps[0], _steps[1], 0);
    for (var i = 0; ; i++) {
      final last = i == _steps.length - 2;
      final down = last ? _lastDown : _quick / 2;
      final up = last ? _lastUp : _quick / 2;
      if (ms < down + up || last) {
        final turn = ms < down
            ? Curves.easeIn.transform(ms / down)
            : 1 +
                  (last ? const Cubic(.3, 1.7, .5, 1) : Curves.easeOut)
                      .transform(((ms - down) / up).clamp(0, 1));
        return (_steps[i], _steps[i + 1], turn);
      }
      ms -= down + up;
    }
  }
}

class _FlipPainter extends CustomPainter {
  _FlipPainter(this.state)
    : value = state.widget.value,
      color = state.widget.color,
      plate = state.widget.plate,
      super(repaint: state._play);
  final _FlipNumberState state;
  final int value;
  final Color color, plate;

  @override
  void paint(Canvas canvas, Size size) {
    final font = state.widget.size;
    final (from, to, turn) = state._now;
    final a = FlipNumber._layout('$from', font, color);
    final b = FlipNumber._layout('$to', font, color);
    final wide = max(a.width, b.width) + font * 0.09;
    final hinge = size.height / 2;

    // Room above and below for anything the type leaves outside its line.
    final top = Rect.fromLTRB(-8, -font * 0.12, wide, hinge);
    final bottom = Rect.fromLTRB(-8, hinge, wide, size.height + font * 0.12);
    void half(TextPainter text, Rect part, [double dark = 0]) {
      canvas
        ..save()
        ..clipRect(part);
      if (turn != 0) canvas.drawRect(part, Paint()..color = plate);
      text.paint(canvas, Offset(0, (size.height - text.height) / 2));
      if (dark > 0) {
        canvas.drawRect(
          part,
          Paint()..color = Colors.black.withValues(alpha: dark),
        );
      }
      canvas.restore();
    }

    void flap(TextPainter text, Rect part, double angle, double dark) {
      canvas
        ..save()
        ..translate(size.width / 2, hinge)
        ..transform(
          (Matrix4.identity()
                ..setEntry(3, 2, 1 / 900)
                ..rotateX(angle))
              .storage,
        )
        ..translate(-size.width / 2, -hinge);
      half(text, part, dark);
      canvas.restore();
    }

    if (turn == 0) {
      half(a, top);
      half(a, bottom);
    } else {
      half(b, top);
      half(a, bottom);
      if (turn < 1) {
        flap(a, top, turn * pi / 2, turn * 0.28);
      } else {
        flap(b, bottom, (turn - 2) * pi / 2, max(0, 2 - turn) * 0.28);
      }
    }
    // The gap between the two halves.
    canvas.drawRect(
      Rect.fromLTRB(-8, hinge - 1.5, wide, hinge + 1.5),
      Paint()..color = plate,
    );
    a.dispose();
    b.dispose();
  }

  @override
  bool shouldRepaint(_FlipPainter old) =>
      old.value != value ||
      old.color != color ||
      old.plate != plate ||
      state._steps.isNotEmpty;
}
