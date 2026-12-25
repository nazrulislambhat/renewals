import 'dart:math';

import 'package:flutter/widgets.dart';

/// Where an icon is at one moment. Distances are for an icon 378 wide.
class Pose {
  const Pose({
    this.x = 0,
    this.y = 0,
    this.turn = 0,
    this.wide = 1,
    this.tall = 1,
    this.spin = 0,
    this.opacity = 1,
  });

  /// In degrees: [turn] is flat on the screen, [spin] is like a coin.
  final double x, y, turn, wide, tall, spin, opacity;

  static const rest = Pose();

  static Pose lerp(Pose a, Pose b, double t) {
    double at(double from, double to) => from + (to - from) * t;
    return Pose(
      x: at(a.x, b.x),
      y: at(a.y, b.y),
      turn: at(a.turn, b.turn),
      wide: at(a.wide, b.wide),
      tall: at(a.tall, b.tall),
      spin: at(a.spin, b.spin),
      opacity: at(a.opacity, b.opacity).clamp(0, 1),
    );
  }

  Matrix4 matrix(double size) {
    final k = size / 378;
    final m = Matrix4.identity();
    if (spin != 0) m.setEntry(3, 2, 0.0012);
    return m
      ..translateByDouble(x * k, y * k, 0, 1)
      ..rotateZ(turn * pi / 180)
      ..rotateY(spin * pi / 180)
      ..scaleByDouble(wide, tall, 1, 1);
  }
}

/// Poses at set times, in milliseconds, each with the curve that leaves it.
class Moves {
  const Moves(this.keys);
  final List<(int, Pose, Curve)> keys;

  static const still = Moves([(0, Pose.rest, Curves.linear)]);

  Duration get length => Duration(milliseconds: keys.last.$1);

  Pose at(double progress) {
    final now = progress * keys.last.$1;
    for (var i = 0; i < keys.length - 1; i++) {
      final (from, a, curve) = keys[i];
      final (to, b, _) = keys[i + 1];
      if (now <= to) {
        final t = to == from
            ? 1.0
            : ((now - from) / (to - from)).clamp(0.0, 1.0);
        return Pose.lerp(a, b, curve.transform(t));
      }
    }
    return keys.last.$2;
  }

  /// The icon arrives, then makes one small move of its own.
  factory Moves.enter(String icon, {int wait = 0}) {
    final own = _ownMove(icon);
    if (own == _Own.drive) {
      const off = Pose(x: -430, turn: -3);
      const ease = Cubic(.2, .8, .2, 1);
      return Moves([
        (0, off, Curves.linear),
        (wait, off, ease),
        (wait + 620, const Pose(x: 14, turn: 3), Curves.easeInOut),
        (wait + 780, Pose.rest, Curves.linear),
      ]);
    }
    const off = Pose(y: -520);
    final landed = wait + 560;
    (int, Pose, Curve) key(double at, int long, Pose p) =>
        (landed + (at * long).round(), p, Curves.easeInOut);
    return Moves([
      (0, off, Curves.linear),
      (wait, off, const Cubic(.5, 0, .9, .6)),
      (wait + 308, const Pose(y: 18, wide: 1.07, tall: .9), Curves.easeOut),
      (wait + 437, const Pose(y: -14, wide: .98, tall: 1.03), Curves.easeInOut),
      (landed, Pose.rest, Curves.easeInOut),
      ...switch (own) {
        _Own.lift => [
          key(.25, 760, const Pose(y: -34)),
          key(.5, 760, Pose.rest),
          key(.75, 760, const Pose(y: -34)),
          key(1, 760, Pose.rest),
        ],
        _Own.ring => [
          key(.15, 760, const Pose(turn: -10)),
          key(.35, 760, const Pose(turn: 9)),
          key(.55, 760, const Pose(turn: -7)),
          key(.75, 760, const Pose(turn: 4)),
          key(1, 760, Pose.rest),
        ],
        _Own.beat => [
          key(.2, 760, const Pose(wide: 1.09, tall: 1.09)),
          key(.4, 760, Pose.rest),
          key(.6, 760, const Pose(wide: 1.09, tall: 1.09)),
          key(1, 760, Pose.rest),
        ],
        _Own.flicker => [
          key(.2, 420, const Pose(opacity: .2)),
          key(.4, 420, Pose.rest),
          key(.6, 420, const Pose(opacity: .45)),
          key(.8, 420, Pose.rest),
        ],
        _Own.roll => [key(1, 700, const Pose(turn: 360))],
        _Own.coin => [key(1, 700, const Pose(spin: 360))],
        _Own.drip => [
          key(.3, 760, const Pose(wide: .92, tall: 1.09)),
          key(.6, 760, const Pose(wide: 1.06, tall: .94)),
          key(1, 760, Pose.rest),
        ],
        _Own.bob => [
          key(.25, 760, const Pose(y: -16, turn: -7)),
          key(.5, 760, Pose.rest),
          key(.75, 760, const Pose(y: -16, turn: 7)),
          key(1, 760, Pose.rest),
        ],
        _Own.drive || _Own.none => const <(int, Pose, Curve)>[],
      },
    ]);
  }

  /// Kept or paid: into the pocket, [to] away from where it is.
  factory Moves.pocket(Offset to) => Moves([
    (0, Pose.rest, Curves.easeOut),
    (130, const Pose(y: 26, wide: 1.05, tall: .94), const Cubic(.5, 0, .8, .5)),
    (520, Pose(x: to.dx, y: to.dy, wide: .05, tall: .05), Curves.linear),
  ]);

  /// Cancelled: it tips over and falls away.
  static const fall = Moves([
    (0, Pose.rest, Curves.easeOut),
    (186, Pose(turn: 13), Cubic(.6, 0, 1, .6)),
    (620, Pose(y: 960, turn: 70), Curves.linear),
  ]);
}

enum _Own { drive, lift, ring, beat, flicker, roll, coin, drip, bob, none }

/// What suits an icon, by the start of its name.
const _moves = {
  _Own.drive: [
    'car', 'motorcycle', 'moped', 'truck', 'bus', 'taxi', 'train', 'subway', //
    'bicycle', 'sailboat', 'airplane', 'tractor', 'person-simple-run',
  ],
  _Own.flicker: [
    'lightning',
    'plug',
    'television',
    'monitor',
    'solar',
    'bold:',
    'sparkle', //
  ],
  _Own.ring: [
    'phone', 'device', 'calendar', 'film', 'scissors', 'wrench', 'hammer', //
    'broom', 'ticket',
  ],
  _Own.beat: [
    'heart', 'first-aid', 'stethoscope', 'hand', 'paw', 'baby', 'star', //
  ],
  _Own.roll: ['steering', 'soccer', 'tennis', 'globe', 'snowflake', 'flower'],
  _Own.lift: ['barbell', 'elevator', 'coins'],
  _Own.coin: ['coin', 'currency', 'credit', 'identification', 'cards', 'book'],
  _Own.drip: ['drop', 'flame', 'coffee', 'jar', 'egg', 'wine'],
  _Own.bob: [
    'music', 'headphones', 'microphone', 'game', 'balloon', 'gift', //
    'confetti',
  ],
};

_Own _ownMove(String icon) {
  for (final MapEntry(key: own, value: names) in _moves.entries) {
    if (names.any(icon.startsWith)) return own;
  }
  return _Own.none;
}
