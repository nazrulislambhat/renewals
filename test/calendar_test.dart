import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/ui/badge.dart';
import 'package:tickpocket/ui/flip_calendar.dart';
import 'package:tickpocket/ui/theme.dart';

void main() {
  testWidgets('pages turn both ways, even when tapped quickly', (t) async {
    var month = const YearMonth(2026, 12);
    var settled = 0;
    final bus = PulseBus();
    addTearDown(bus.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: StatefulBuilder(
                builder: (_, set) => FlipCalendar(
                  month: month,
                  today: DateTime.utc(2026, 12, 23),
                  renewalsFor: (_) => const [],
                  bus: bus,
                  onMonth: (m) => set(() => month = m),
                  onSettled: () => settled++,
                  onDay: (_, _) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Finder title(String s) => find.textContaining(s, findRichText: true);
    expect(title('December'), findsOneWidget);

    await t.tap(find.byTooltip('Next month'));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    // Still turning: the page really is animating, not just swapping.
    expect(settled, 0);
    await t.pump(const Duration(milliseconds: 200));
    expect(settled, 0);
    await t.pumpAndSettle();
    expect(title('January'), findsOneWidget);
    expect(settled, 1);

    await t.tap(find.byTooltip('Previous month'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byTooltip('Next month'));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byTooltip('Next month'));
    await t.pumpAndSettle();
    expect(month, const YearMonth(2027, 2));
    expect(title('February'), findsOneWidget);
    expect(settled, 2);
    expect(t.takeException(), isNull);
  });
}
