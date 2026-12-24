import 'package:flutter/material.dart';

import 'brand_mark.dart';
import 'line_icon.dart';
import 'theme.dart';

/// Computers and large tablets get the tabs down the side instead.
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

/// How wide a single column of rows may grow.
double columnWidth(BuildContext context) => isWide(context) ? 640 : 480;

const tabs = [
  (Line.calendar, 'Calendar'),
  (Line.list, 'Everything'),
  (Line.sliders, 'Settings'),
];

class SideNav extends StatelessWidget {
  const SideNav({super.key, required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 236,
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(right: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        right: false,
        child: Material(
          type: MaterialType.transparency,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 26, 16, 20),
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 10, bottom: 28),
                child: Row(
                  children: [
                    BrandMark(size: 34),
                    SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: BrandName(size: 21),
                      ),
                    ),
                  ],
                ),
              ),
              for (final (i, (icon, label)) in tabs.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _item(context, i, icon, label),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i, Line icon, String label) {
    final c = context.colors;
    final on = i == selected;
    final color = on ? c.onButton : c.ink;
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
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                LineIcon(icon, size: 22, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
