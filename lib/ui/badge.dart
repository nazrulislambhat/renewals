import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'theme.dart';

/// Tells calendar badges to swell when their row scrolls into view.
class PulseBus extends ChangeNotifier {
  String? key;

  void pulse(String k) {
    key = k;
    notifyListeners();
  }
}

/// A coloured tile with the first letter of the name.
class NameTile extends StatelessWidget {
  const NameTile({
    super.key,
    required this.name,
    required this.color,
    required this.size,
  });

  final String name;
  final int color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fill = Color(color);
    final dark = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark;
    final letter = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: context.colors.paperEdge, width: 0.5),
        ),
        child: Text(
          letter,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size * 0.52,
            height: 1,
            fontWeight: FontWeight.w700,
            color: dark ? Colors.white : const Color(0xFF111113),
          ),
        ),
      ),
    );
  }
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
