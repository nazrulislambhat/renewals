import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:path_parsing/path_parsing.dart';

import '../core/billing.dart';
import '../core/brands.dart';
import '../core/things.dart';
import '../services/logos.dart';
import 'icon_art.dart';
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
        errorBuilder: (_, _, _) => _letter(context),
      );
    } else {
      final brand = Logos.instance.brandFor(logo, name);
      final icon = _iconFor(logo, name);
      face = brand != null && brand.kind == BrandKind.glyph
          ? CustomPaint(painter: _GlyphPainter(brand))
          : icon != null
          ? ColoredBox(
              color: context.colors.chip,
              child: Center(
                child: ArtIcon(
                  icon,
                  size: size * 0.66,
                  color: context.colors.ink,
                ),
              ),
            )
          : _letter(context);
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

  Widget _letter(BuildContext context) {
    final c = context.colors;
    final plain = color == neutralTile;
    return ColoredBox(
      color: plain ? c.chip : Color(color),
      child: Center(
        child: Text(
          _initial(name),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size * 0.46,
            height: 1,
            fontWeight: FontWeight.w700,
            color: plain ? c.ink : _on(color),
          ),
        ),
      ),
    );
  }
}

/// An everyday icon, for something without a logo of its own.
ShapeArt? _iconFor(String logo, String name) {
  final picked = logo.startsWith('icon:');
  if (!picked && (logo != LogoRef.auto || Things.instance.find(name) == null)) {
    return null;
  }
  return switch (IconArt.of(logo, name)) {
    final ShapeArt shape => shape,
    _ => null,
  };
}

String _initial(String name) =>
    name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();

/// The same tile as a picture file, for notifications.
Future<Uint8List> drawLogo(String name, String logo, int color) async {
  const side = 192.0;
  final tile = Offset.zero & const Size.square(side);
  final image = switch (LogoTile.imageFor(logo, name)) {
    final provider? => await _loaded(provider),
    null => null,
  };
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..clipRRect(
      RRect.fromRectAndRadius(tile, const Radius.circular(side * 0.26)),
    );
  // A colour logo keeps its colours. Everything else is white on red, as in
  // the app.
  final art = IconArt.of(logo, name);
  if (art is ShapeArt) {
    canvas.drawRect(tile, Paint()..color = const Color(0xFFC5161D));
    canvas
      ..save()
      ..translate(side * 0.13, side * 0.13);
    art.paint(canvas, const Size.square(side * 0.74), Colors.white);
    canvas.restore();
  } else if (image != null) {
    paintImage(
      canvas: canvas,
      rect: tile,
      image: image.image,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    );
  } else {
    canvas.drawRect(tile, Paint()..color = Color(color));
    final letter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: _initial(name),
        style: TextStyle(
          fontFamily: 'Instrument Sans',
          fontSize: side * 0.46,
          height: 1,
          fontWeight: FontWeight.w700,
          color: _on(color),
        ),
      ),
    )..layout();
    letter
      ..paint(canvas, tile.center - letter.size.center(Offset.zero))
      ..dispose();
  }
  final picture = recorder.endRecording();
  final result = await picture.toImage(side.round(), side.round());
  picture.dispose();
  image?.dispose();
  final png = await result.toByteData(format: ui.ImageByteFormat.png);
  result.dispose();
  return png!.buffer.asUint8List();
}

Future<ImageInfo?> _loaded(ImageProvider provider) {
  final done = Completer<ImageInfo?>();
  final stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  void finish(ImageInfo? image) {
    if (!done.isCompleted) done.complete(image);
    stream.removeListener(listener);
  }

  listener = ImageStreamListener(
    (image, _) => finish(image),
    onError: (_, _) => finish(null),
  );
  stream.addListener(listener);
  return done.future.timeout(const Duration(seconds: 5), onTimeout: () => null);
}

Color _on(int background) =>
    ThemeData.estimateBrightnessForColor(Color(background)) == Brightness.dark
    ? Colors.white
    : const Color(0xFF16181A);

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
