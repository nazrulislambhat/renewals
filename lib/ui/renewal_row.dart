import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'editor_page.dart';
import 'fit_width.dart';
import 'side_nav.dart';
import 'theme.dart';

Future<void> openEditor(
  BuildContext context, {
  required AppStore store,
  required Reminders reminders,
  required DateTime today,
  Subscription? existing,
  DateTime? startDate,
}) {
  final page = EditorPage(
    store: store,
    reminders: reminders,
    today: today,
    existing: existing,
    startDate: startDate,
  );
  if (!isWide(context)) {
    return Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => page));
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 780),
        child: page,
      ),
    ),
  );
}

extension PriceOf on Currency {
  /// Empty when no price was given, rather than a misleading zero.
  String priceOf(Subscription s) =>
      s.amountMinor > 0 ? format(s.amountMinor) : '';
}

/// One line in a list: a date or logo, the name, and the price.
class RenewalRow extends StatelessWidget {
  const RenewalRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.muted,
    required this.onTap,
    this.height = 62,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final String price;

  /// No reminders are set for it.
  final bool muted;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        letterSpacing: -0.2,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (muted)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.notifications_off_outlined,
                    size: 17,
                    color: c.muted,
                    semanticLabel: 'No reminders',
                  ),
                ),
              const SizedBox(width: 10),
              FitWidth(
                child: Text(
                  price,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
