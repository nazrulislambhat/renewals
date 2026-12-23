import 'dart:math';
import 'dart:typed_data';

/// How to place an uploaded picture on a square tile. Pure Dart.
class LogoFit {
  const LogoFit({
    required this.background,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.scale,
  });

  /// Opaque ARGB colour behind the logo.
  final int background;

  /// Part of the picture to keep, in pixels.
  final int left, top, width, height;

  /// Longest side of the kept part as a fraction of the tile. 1 fills it.
  final double scale;

  static const _tolerance = 26;

  /// [rgba] is straight (not premultiplied) RGBA, 4 bytes a pixel.
  factory LogoFit.of(Uint8List rgba, int w, int h) {
    int at(int x, int y) => (y * w + x) * 4;
    final corners = [at(0, 0), at(w - 1, 0), at(0, h - 1), at(w - 1, h - 1)];
    final clear = corners.where((i) => rgba[i + 3] < 24).length;

    if (clear >= 3) return _transparent(rgba, w, h);

    bool near(int a, int r, int g, int b) =>
        rgba[a + 3] < 24 ||
        ((rgba[a] - r).abs() <= _tolerance &&
            (rgba[a + 1] - g).abs() <= _tolerance &&
            (rgba[a + 2] - b).abs() <= _tolerance);

    final c = corners.first;
    final r = rgba[c], g = rgba[c + 1], b = rgba[c + 2];
    if (!corners.every((i) => near(i, r, g, b))) {
      // A photo or a full-bleed picture: fill the tile from its middle.
      final side = min(w, h);
      return LogoFit(
        background: _argb(r, g, b),
        left: (w - side) ~/ 2,
        top: (h - side) ~/ 2,
        width: side,
        height: side,
        scale: 1,
      );
    }

    // A logo on a plain background: trim the empty border, keep the colour.
    final box = _bounds(w, h, (x, y) => !near(at(x, y), r, g, b));
    if (box == null) {
      return LogoFit(
        background: _argb(r, g, b),
        left: 0,
        top: 0,
        width: w,
        height: h,
        scale: 1,
      );
    }
    final (l, t, bw, bh) = box;
    // Artwork that touches two opposite edges was drawn to fill its frame.
    final bleeds = bw >= w * 0.98 || bh >= h * 0.98;
    return LogoFit(
      background: _argb(r, g, b),
      left: l,
      top: t,
      width: bw,
      height: bh,
      scale: bleeds && _squarish(bw, bh) ? 1 : _comfortable(bw, bh),
    );
  }

  static LogoFit _transparent(Uint8List rgba, int w, int h) {
    final box = _bounds(w, h, (x, y) => rgba[(y * w + x) * 4 + 3] >= 24);
    if (box == null) {
      return LogoFit(
        background: 0xFFFFFFFF,
        left: 0,
        top: 0,
        width: w,
        height: h,
        scale: 1,
      );
    }
    final (l, t, bw, bh) = box;
    var solid = 0;
    var light = 0.0;
    for (var y = t; y < t + bh; y++) {
      for (var x = l; x < l + bw; x++) {
        final i = (y * w + x) * 4;
        if (rgba[i + 3] < 128) continue;
        solid++;
        light +=
            (0.299 * rgba[i] + 0.587 * rgba[i + 1] + 0.114 * rgba[i + 2]) / 255;
      }
    }
    // Already an app icon with rounded corners: fill the tile, and let its own
    // edge colour cover the corners.
    if (solid > bw * bh * 0.86 && _squarish(bw, bh)) {
      final inset = max<int>(1, bw ~/ 40);
      final mid = ((t + bh ~/ 2) * w + l + inset) * 4;
      return LogoFit(
        background: _argb(rgba[mid], rgba[mid + 1], rgba[mid + 2]),
        left: l,
        top: t,
        width: bw,
        height: bh,
        scale: 1,
      );
    }
    final mostlyWhite = solid > 0 && light / solid > 0.82;
    return LogoFit(
      background: mostlyWhite ? 0xFF111113 : 0xFFFFFFFF,
      left: l,
      top: t,
      width: bw,
      height: bh,
      scale: _comfortable(bw, bh),
    );
  }

  static bool _squarish(int w, int h) => w / h > 0.85 && w / h < 1.18;

  /// Wide wordmarks get more of the tile so they stay readable.
  static double _comfortable(int w, int h) =>
      max(w, h) / min(w, h) > 1.6 ? 0.86 : 0.72;

  static int _argb(int r, int g, int b) => 0xFF000000 | r << 16 | g << 8 | b;

  static (int, int, int, int)? _bounds(
    int w,
    int h,
    bool Function(int x, int y) ink,
  ) {
    var l = w, t = h, r = -1, b = -1;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!ink(x, y)) continue;
        if (x < l) l = x;
        if (x > r) r = x;
        if (y < t) t = y;
        if (y > b) b = y;
      }
    }
    return r < 0 ? null : (l, t, r - l + 1, b - t + 1);
  }
}
