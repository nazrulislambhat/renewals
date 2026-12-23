import 'package:flutter/material.dart';

/// Shrinks what sits at the end of a row rather than squeezing out the name,
/// with very long prices or very large text.
class FitWidth extends StatelessWidget {
  const FitWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * 0.4,
    ),
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );
}
