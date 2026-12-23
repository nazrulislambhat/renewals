import 'dart:math';
import 'dart:typed_data';

/// Geometry for a sheet of paper curling up over its top edge.
///
/// The sheet wraps round an invisible, slightly tilted cylinder that rolls from
/// the bottom of the page to the binding. Once over the top, the sheet swings
/// away behind the rings. Pure Dart so it can be tested without a screen.
class CurlMesh {
  CurlMesh._(
    this.positions,
    this.texture,
    this.colors,
    this.front,
    this.back,
    this.foldLeft,
    this.foldRight,
  );

  final Float32List positions;
  final Float32List texture;
  final Int32List colors;

  /// Triangle indices for the printed side and the blank side. Draw front
  /// first: the blank side is always nearer the viewer.
  final Uint16List front;
  final Uint16List back;

  /// Lowest point of the curl on each side, where its shadow starts.
  final double foldLeft;
  final double foldRight;

  static const cols = 10;
  static const rows = 48;

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
  static double _ease(double t) => t * t * (3 - 2 * t);

  /// [progress] 0 is flat, 1 is fully turned and out of sight.
  factory CurlMesh(
    double width,
    double height,
    double progress, {
    double textureScale = 1,
  }) {
    final p = progress.clamp(0.0, 1.0);
    // The roll and the swing overlap, so the sheet never stands at full height
    // over the total above the calendar.
    final r = (p / 0.82).clamp(0.0, 1.0);
    // Mostly eased, with some straight-line speed so it responds at once.
    final roll = 0.4 * r + 0.6 * _ease(r);
    final swing = _ease(((p - 0.36) / 0.64).clamp(0.0, 1.0));
    final radius = _lerp(height * 0.13, height * 0.035, roll);
    final tilt = width * 0.13 * sin(pi * roll);
    final foldMid = _lerp(height, -radius, roll);
    // Paper leaning towards the viewer looks shorter than it is.
    final lift = 0.72 * cos(swing * pi / 2);

    final n = (cols + 1) * (rows + 1);
    final pos = Float32List(n * 2);
    final tex = Float32List(n * 2);
    final col = Int32List(n);
    final isBack = List.filled(n, false);

    var i = 0;
    for (var row = 0; row <= rows; row++) {
      final y = height * row / rows;
      for (var c = 0; c <= cols; c++, i++) {
        final u = c / cols;
        final x = width * u;
        // The right side lifts first.
        final fold = foldMid - tilt * (u - 0.5);
        final d = y - fold;
        double py, z, angle;
        if (d <= 0) {
          (py, z, angle) = (y, 0, 0);
        } else if (d < pi * radius) {
          angle = d / radius;
          py = fold + radius * sin(angle);
          z = radius * (1 - cos(angle));
        } else {
          angle = pi;
          py = fold - (d - pi * radius);
          z = 2 * radius;
        }
        if (py < 0) py *= lift;
        final scale = 1 + z / 1400;
        pos[i * 2] = width / 2 + (x - width / 2) * scale;
        pos[i * 2 + 1] = py;
        tex[i * 2] = x * textureScale;
        tex[i * 2 + 1] = y * textureScale;
        isBack[i] = angle > pi / 2;

        // Darkest where the paper is edge-on, brighter as it faces the light.
        final edgeOn = sin(angle);
        final shade = isBack[i]
            ? 1 - 0.2 * edgeOn - 0.08 * swing
            : 1 - 0.14 * edgeOn;
        final v = (shade.clamp(0.0, 1.0) * 255).round();
        col[i] = (0xFF << 24 | v << 16 | v << 8 | v).toSigned(32);
      }
    }

    final front = <int>[];
    final back = <int>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final a = r * (cols + 1) + c;
        final b = a + 1;
        final d = a + cols + 1;
        final e = d + 1;
        (isBack[d] && isBack[e] ? back : front).addAll([a, b, d, b, e, d]);
      }
    }
    return CurlMesh._(
      pos,
      tex,
      col,
      Uint16List.fromList(front),
      Uint16List.fromList(back),
      foldMid + tilt / 2 + radius,
      foldMid - tilt / 2 + radius,
    );
  }
}
