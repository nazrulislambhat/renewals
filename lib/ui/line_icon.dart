import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

import 'badge.dart';

/// The app's own thin, round-ended icons, drawn in a 24 x 24 box.
enum Line {
  calendar(
    'M4 7a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z'
    'M4 10h16M8 3v4M16 3v4',
  ),
  list('M4 6h16M4 12h16M4 18h10'),
  sliders(
    'M5 7h9M18 7h1M5 17h1M10 17h9'
    'M16 5a2 2 0 1 0 0 4a2 2 0 0 0 0-4zM8 15a2 2 0 1 0 0 4a2 2 0 0 0 0-4z',
  ),
  search('M11 4a7 7 0 1 0 0 14a7 7 0 0 0 0-14zM16.5 16.5L21 21'),
  plus('M12 4.5v15M4.5 12h15'),
  back('M15 5l-7 7l7 7'),
  next('M9 5l7 7l-7 7'),
  close('M6.500 6.500l11 11M17.500 6.500l-11 11'),
  minus('M6 12h12'),
  check('M5 12.5l4.5 4.5L19 7.5'),
  play('M8 5.5v13l10.500-6.500z');

  const Line(this.data);
  final String data;
}

class LineIcon extends StatelessWidget {
  const LineIcon(this.line, {super.key, this.size, this.color, this.width});
  final Line line;
  final double? size;
  final Color? color;

  /// Thickness of the line in the 24 x 24 box.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _LinePainter(
        line,
        color ?? theme.color ?? Colors.black,
        width ?? 1.9,
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.line, this.color, this.width);
  final Line line;
  final Color color;
  final double width;

  static final _paths = <Line, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    final path = _paths.putIfAbsent(line, () {
      final p = SvgPathBuilder();
      writeSvgPathDataToPath(line.data, p);
      return p.path;
    });
    canvas
      ..scale(size.width / 24)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.line != line || old.color != color || old.width != width;
}

/// The round + at the top of a tab.
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: 'Add a renewal',
    style: IconButton.styleFrom(fixedSize: const Size.square(44)),
    icon: const LineIcon(Line.plus, size: 22, width: 2.4),
    onPressed: onPressed,
  );
}
