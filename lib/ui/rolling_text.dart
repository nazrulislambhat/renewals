import 'package:flutter/material.dart';

/// Rolls only the characters that change, one after another, and leaves the
/// rest perfectly still.
class RollingText extends StatefulWidget {
  const RollingText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  late String _old = widget.text;

  @override
  void didUpdateWidget(RollingText old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    _old = old.text;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Size _measure(String s, TextStyle style, TextScaler scaler) {
    final p = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final size = p.size;
    p.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    // Line up from the right so pence stay under pence as the price grows.
    final next = widget.text;
    final length = next.length > _old.length ? next.length : _old.length;
    final from = _old.padLeft(length);
    final to = next.padLeft(length);
    final height = _measure('0', style, scaler).height;

    final slots = <Widget>[];
    var changed = 0;
    for (var i = 0; i < length; i++) {
      final a = from[i].trim(), b = to[i].trim();
      final delay = a == b ? 0.0 : (changed++ * 0.09).clamp(0.0, 0.45);
      slots.add(
        _Slot(
          from: a,
          to: b,
          fromWidth: a.isEmpty ? 0 : _measure(a, style, scaler).width,
          toWidth: b.isEmpty ? 0 : _measure(b, style, scaler).width,
          height: height,
          style: style,
          animation: _controller.drive(
            CurveTween(
              curve: Interval(delay, delay + 0.55, curve: Curves.easeOutCubic),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: next,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: slots),
      ),
    );
  }
}

class _Slot extends AnimatedWidget {
  const _Slot({
    required Animation<double> animation,
    required this.from,
    required this.to,
    required this.fromWidth,
    required this.toWidth,
    required this.height,
    required this.style,
  }) : super(listenable: animation);

  final String from, to;
  final double fromWidth, toWidth, height;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    if (from == to || t == 1) {
      return SizedBox(
        width: toWidth,
        height: height,
        child: Text(to, style: style, softWrap: false),
      );
    }
    Widget glyph(String s, double dy) => Positioned(
      left: 0,
      top: dy * height,
      child: Text(s, style: style, softWrap: false),
    );
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0, 0.22, 0.78, 1],
      ).createShader(r),
      child: SizedBox(
        width: fromWidth + (toWidth - fromWidth) * t,
        height: height,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [glyph(from, -t), glyph(to, 1 - t)],
        ),
      ),
    );
  }
}
