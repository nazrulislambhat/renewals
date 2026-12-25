import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

import '../core/billing.dart';
import '../core/brands.dart';
import '../core/things.dart';
import '../services/logos.dart';
import 'badge.dart' show SvgPathBuilder;

/// The picture for an item: a shape that takes any colour, or a photo or logo
/// that keeps its own.
sealed class IconArt {
  const IconArt();

  /// [logo] is a [LogoRef].
  factory IconArt.of(String logo, String name) {
    final things = Things.instance;
    if (logo.startsWith('icon:')) return ShapeArt.icon(logo.substring(5));
    final image = Logos.instance.imageFor(logo);
    if (image != null) return PhotoArt(MemoryImage(image));
    final auto = logo == LogoRef.auto;
    final exact = auto ? things.named(name) : null;
    if (exact != null) return ShapeArt.icon(exact.icon);
    final brand = Logos.instance.brandFor(logo, name);
    if (brand?.kind == BrandKind.glyph) return ShapeArt.brand(brand!);
    final thing = things.find(name);
    // A small colour logo looks poor this big, so an icon comes first unless
    // someone picked the logo.
    if (brand?.kind == BrandKind.colour && (!auto || thing == null)) {
      return PhotoArt(AssetImage('assets/logos/color/${brand!.slug}.png'));
    }
    return ShapeArt.icon(thing?.icon ?? Things.plain);
  }

  factory IconArt.item(Subscription s) => IconArt.of(s.logo, s.name);
}

class PhotoArt extends IconArt {
  const PhotoArt(this.image);
  final ImageProvider image;
}

class ShapeArt extends IconArt {
  const ShapeArt._(this.id, this.data, this.box, this.inset);

  factory ShapeArt.icon(String name) {
    final paths = Things.instance.paths;
    final data = paths[name] ?? paths[Things.plain] ?? '';
    return ShapeArt._(name, data, 256, 0);
  }

  /// Company marks fill their box to the edge; the icons leave a little room.
  factory ShapeArt.brand(Brand b) =>
      ShapeArt._('brand:${b.slug}', b.data, 24, 0.09);

  /// The icon's name, which also decides how it moves.
  final String id;
  final String data;
  final double box;
  final double inset;

  static final _paths = <String, Path>{};

  void paint(Canvas canvas, Size size, Color color) {
    final path = _paths.putIfAbsent(id, () {
      final p = SvgPathBuilder();
      if (data.isNotEmpty) writeSvgPathDataToPath(data, p);
      return p.path;
    });
    final side = size.shortestSide;
    canvas
      ..save()
      ..translate(side * inset, side * inset)
      ..scale(side * (1 - inset * 2) / box)
      ..drawPath(path, Paint()..color = color)
      ..restore();
  }
}

/// Draws an [IconArt] in one colour, or a photo on a rounded tile.
class ArtIcon extends StatelessWidget {
  const ArtIcon(this.art, {super.key, required this.size, required this.color});
  final IconArt art;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: switch (art) {
        final ShapeArt shape => CustomPaint(
          painter: _ShapePainter(shape, color),
        ),
        PhotoArt(:final image) => Center(
          child: ClipRRect(
            // Big photos are shown smaller, so they stay sharp.
            borderRadius: BorderRadius.circular(
              size * (size > 100 ? 0.15 : 0.2),
            ),
            child: Image(
              image: image,
              width: size * (size > 100 ? 0.56 : 0.8),
              height: size * (size > 100 ? 0.56 : 0.8),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => CustomPaint(
                painter: _ShapePainter(ShapeArt.icon(Things.plain), color),
              ),
            ),
          ),
        ),
      },
    ),
  );
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shape, this.color);
  final ShapeArt shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => shape.paint(canvas, size, color);

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.shape.id != shape.id || old.color != color;
}
