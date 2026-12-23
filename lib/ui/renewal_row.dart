import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'editor_page.dart';
import 'theme.dart';

Future<void> openEditor(
  BuildContext context, {
  required AppStore store,
  required Reminders reminders,
  required DateTime today,
  Subscription? existing,
  DateTime? startDate,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => EditorPage(
      store: store,
      reminders: reminders,
      today: today,
      existing: existing,
      startDate: startDate,
    ),
  ),
);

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
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final String price;

  /// No reminders are set for it.
  final bool muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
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
