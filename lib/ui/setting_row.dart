import 'package:flutter/material.dart';

import 'fit_width.dart';
import 'line_icon.dart';
import 'top_nav.dart' show isWide;
import 'theme.dart';

/// One line in Settings: a name, and what it is set to at the end.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
  });
  final String title;
  final String? subtitle;

  /// The current choice, in quiet text.
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = !isWide(context);
    final end =
        trailing ??
        (value == null
            ? null
            : Text(
                value!,
                style: TextStyle(
                  fontSize: phone ? 18 : 16,
                  color: phone ? c.ink : c.muted,
                ),
              ));
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: phone
                ? Border(top: BorderSide(color: c.line, width: 1.5))
                : Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: phone ? 18 : 16,
                        fontWeight: phone
                            ? FontWeight.w600
                            : subtitle == null
                            ? FontWeight.w400
                            : FontWeight.w500,
                        color: danger ? c.red : c.ink,
                      ),
                    ),
                    if (subtitle case final text?)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          text,
                          style: TextStyle(fontSize: 14, color: c.muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (end != null) ...[
                const SizedBox(width: 14),
                FitWidth(child: end),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A line that is on or off. Tapping anywhere on it switches it.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.on,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SettingRow(
    title: title,
    subtitle: subtitle,
    onTap: () => onChanged(!on),
    trailing: Switch(value: on, onChanged: onChanged),
  );
}

/// Lets someone pick one of a few things from a sheet.
Future<T?> pickOne<T>(
  BuildContext context, {
  required String title,
  required T value,
  required Map<T, String> options,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheet) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 24,
              letterSpacing: -0.6,
              fontWeight: FontWeight.w600,
              color: sheet.colors.ink,
            ),
          ),
          const SizedBox(height: 8),
          for (final MapEntry(:key, value: label) in options.entries)
            Semantics(
              selected: key == value,
              child: SettingRow(
                title: label,
                trailing: key == value
                    ? LineIcon(Line.check, size: 22, color: sheet.colors.ink)
                    : null,
                onTap: () => Navigator.pop(sheet, key),
              ),
            ),
        ],
      ),
    ),
  ),
);
