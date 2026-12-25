import 'package:flutter/material.dart';

import 'brand_mark.dart';
import 'line_icon.dart';
import 'theme.dart';

/// Computers and large tablets get the tabs along the top instead.
bool isWide(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  // A phone on its side is wide too, but far too short for the calendar.
  return size.width >= 900 && size.height >= 480;
}

/// Wide enough for the wall calendar, the table and two-part windows.
bool isRoomy(BuildContext context) => MediaQuery.sizeOf(context).width >= 1100;

/// How wide a single column of rows may grow.
double columnWidth(BuildContext context) => isWide(context) ? 640 : 480;

/// The widest a page's contents grow on a very large screen.
const pageWidth = 1680.0;

const tabs = [
  (Line.calendar, 'Calendar'),
  (Line.list, 'Everything'),
  (Line.sliders, 'Settings'),
];

class TopNav extends StatelessWidget {
  const TopNav({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onAdd,
  });
  final int selected;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: pageWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 16, 40, 12),
              child: Row(
                children: [
                  // Shrinks a little rather than pushing Add off the edge.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          const BrandMark(size: 40),
                          const SizedBox(width: 4),
                          const BrandName(size: 22),
                          const SizedBox(width: 32),
                          for (final (i, (_, label)) in tabs.indexed)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: _tab(context, i, label),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Tooltip(
                    message: 'Add a renewal',
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        backgroundColor: c.accent,
                        foregroundColor: c.onAccent,
                      ),
                      onPressed: onAdd,
                      child: const Text('Add'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i, String label) {
    final c = context.colors;
    final on = i == selected;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? c.button : Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelected(i),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: on ? c.onButton : c.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
