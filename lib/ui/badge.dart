import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:path_parsing/path_parsing.dart';

import '../core/billing.dart';
import '../core/brands.dart';
import '../services/logos.dart';
import 'theme.dart';

/// Tells calendar badges to swell when their row scrolls into view.
class PulseBus extends ChangeNotifier {
  String? key;

  void pulse(String k) {
    key = k;
    notifyListeners();
  }
}

/// The service's logo, or a coloured tile with its first letter.
class LogoTile extends StatelessWidget {
  const LogoTile({
    super.key,
    required this.name,
    required this.logo,
    required this.color,
    required this.size,
  });

  LogoTile.of(Subscription s, {super.key, required this.size})
    : name = s.name,
      logo = s.logo,
      color = s.color;

  final String name;

  /// See [LogoRef].
  final String logo;
  final int color;
  final double size;

  /// The picture this tile shows, if it uses one, so it can be loaded early.
  static ImageProvider? imageFor(String logo, String name) {
    final bytes = Logos.instance.imageFor(logo);
    if (bytes != null) return MemoryImage(bytes);
    final brand = Logos.instance.brandFor(logo, name);
    return brand?.kind == BrandKind.colour
        ? AssetImage('assets/logos/color/${brand!.slug}.png')
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final image = imageFor(logo, name);
    final Widget face;
    if (image != null) {
      face = Image(
        image: image,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => _letter(),
      );
    } else {
      final brand = Logos.instance.brandFor(logo, name);
      face = brand != null && brand.kind == BrandKind.glyph
          ? CustomPaint(painter: _GlyphPainter(brand))
          : _letter();
    }
    final radius = BorderRadius.circular(size * 0.26);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: context.colors.paperEdge, width: 0.5),
        ),
        child: ClipRRect(borderRadius: radius, child: face),
      ),
    );
  }

  Widget _letter() => ColoredBox(
    color: Color(color),
    child: Center(
      child: Text(
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * 0.52,
          height: 1,
          fontWeight: FontWeight.w700,
          color: _on(color),
        ),
      ),
    ),
  );
}

Color _on(int background) =>
    ThemeData.estimateBrightnessForColor(Color(background)) == Brightness.dark
    ? Colors.white
    : const Color(0xFF111113);

/// Draws a brand's one-colour mark on its own colour.
class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.brand);
  final Brand brand;

  static final _paths = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Color(brand.color));
    final path = _paths.putIfAbsent(brand.slug, () {
      final p = SvgPathBuilder();
      writeSvgPathDataToPath(brand.data, p);
      return p.path;
    });
    // Icons are drawn in a 24 x 24 box.
    final k = size.width * 0.6 / 24;
    canvas
      ..translate(size.width * 0.2, size.height * 0.2)
      ..scale(k)
      ..drawPath(path, Paint()..color = _on(brand.color));
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.brand != brand;
}

class SvgPathBuilder extends PathProxy {
  final path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

/// Springs up and settles whenever [pulseKey] is announced on [bus].
class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    required this.bus,
    required this.pulseKeys,
    required this.child,
  });

  final PulseBus bus;
  final Set<String> pulseKeys;
  final Widget child;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void initState() {
    super.initState();
    widget.bus.addListener(_onPulse);
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (old.bus != widget.bus) {
      old.bus.removeListener(_onPulse);
      widget.bus.addListener(_onPulse);
    }
  }

  @override
  void dispose() {
    widget.bus.removeListener(_onPulse);
    _scale.dispose();
    super.dispose();
  }

  void _onPulse() {
    if (!widget.pulseKeys.contains(widget.bus.key)) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    // A kick of velocity from rest: swells to about 1.25x, then settles at 1.
    _scale.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1,
          stiffness: 320,
          ratio: 0.55,
        ),
        _scale.value,
        1,
        9,
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}
