import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/auth/session.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/config.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/services/reminder_style.dart';
import 'package:tickpocket/services/reminders.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';

/// Stands in for Android's notification settings.
class _Phone extends Reminders {
  _Phone({required bool allowed, this.broken = false}) {
    this.allowed = allowed;
  }
  final bool broken;
  var asked = 0;

  @override
  Future<void> refreshStatus() async {
    if (broken) throw Exception('no answer from Android');
  }

  @override
  Future<bool> askPermission() async {
    asked++;
    allowed = true;
    notifyListeners();
    return true;
  }
}

void main() {
  final today = dateOnly(DateTime.now());

  Future<(AppStore, _Phone)> open(
    WidgetTester t, {
    List<Subscription> items = const [],
    Size size = const Size(411, 891),
    double text = 1,
    bool allowed = false,
    bool broken = false,
  }) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance());
    await store.open(null, null);
    for (final s in items) {
      await store.save(s);
    }
    final phone = _Phone(allowed: allowed, broken: broken);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: AppShell(
          store: store,
          session: AppSession(store),
          reminders: phone,
          today: today,
        ),
      ),
    );
    await t.pumpAndSettle();
    return (store, phone);
  }

  Future<void> tapText(WidgetTester t, String s) async {
    await t.ensureVisible(find.text(s).last);
    await t.pumpAndSettle();
    await t.tap(find.text(s).last);
    await t.pumpAndSettle();
  }

  testWidgets('add an item with preset and custom reminders', (t) async {
    final (store, phone) = await open(t);
    await tapText(t, 'Add a renewal');
    await t.enterText(find.widgetWithText(TextFormField, 'Name'), 'Rent');
    await t.enterText(
      find.widgetWithText(TextFormField, 'Price (optional)'),
      '18000',
    );
    await tapText(t, 'Yearly');
    await t.scrollUntilVisible(
      find.text('Custom'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapText(t, '1 week before');
    await tapText(t, 'Custom');
    await t.enterText(find.widgetWithText(TextField, 'How many'), '5');
    await tapText(t, 'Add');
    expect(find.text('5 days before'), findsOneWidget);
    await tapText(t, 'Save');

    final s = store.items.single;
    expect(s.name, 'Rent');
    expect(s.amountMinor, 1800000);
    expect(s.cycle, BillingCycle.yearly);
    expect(s.reminders, [10080, 7200, 1440]);
    expect(phone.asked, 1, reason: 'permission is asked for once');
    expect(planReminders([s], DateTime.now()), isNotEmpty);
    expect(find.textContaining('Next reminder'), findsOneWidget);
    expect(find.text('Rent'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('an item is saved even if Android gives no answer', (t) async {
    final (store, _) = await open(t, broken: true);
    await tapText(t, 'Add a renewal');
    await t.enterText(find.widgetWithText(TextFormField, 'Name'), 'Gym');
    await tapText(t, 'Save');
    expect(store.items.single.name, 'Gym');
  });

  testWidgets('tabs, search, sorting and appearance', (t) async {
    Subscription item(String name, int price, int inDays, BillingCycle c) =>
        Subscription(
          id: AppStore.newId(),
          name: name,
          amountMinor: price,
          cycle: c,
          anchor: today.add(Duration(days: inDays)),
          color: 0xFF111113,
        );
    final (store, _) = await open(
      t,
      allowed: true,
      items: [
        item('Domain', 109900, 200, BillingCycle.yearly),
        item('Music', 11900, 3, BillingCycle.monthly),
        item('Old bill', 5000, -40, BillingCycle.once),
      ],
    );
    await tapText(t, 'Everything');
    double y(String s) => t.getTopLeft(find.text(s).last).dy;
    expect(y('Music'), lessThan(y('Domain')));
    expect(y('Finished'), lessThan(y('Old bill')));
    await tapText(t, 'Price');
    expect(y('Domain'), lessThan(y('Music')));
    await t.enterText(find.byType(TextField), 'dom');
    await t.pumpAndSettle();
    expect(find.text('Old bill'), findsNothing);
    expect(find.text('Domain'), findsWidgets);

    await tapText(t, 'Settings');
    await tapText(t, 'Match phone');
    await tapText(t, 'Dark');
    expect(store.appearance.value, ThemeMode.dark);
    expect(t.takeException(), isNull);
  });

  testWidgets('sound, lock screen and prices', (t) async {
    final (_, phone) = await open(
      t,
      allowed: true,
      items: [
        Subscription(
          id: AppStore.newId(),
          name: 'Music',
          amountMinor: 11900,
          cycle: BillingCycle.monthly,
          anchor: today.add(const Duration(days: 3)),
          color: neutralTile,
        ),
      ],
    );
    await tapText(t, 'Settings');
    await tapText(t, 'Hide prices');
    expect(phone.style.hidePrices, isTrue);
    await tapText(t, 'Sound and lock screen');
    expect(find.text('Music renews in 2 days'), findsOneWidget);
    expect(find.textContaining('₹119'), findsNothing);
    await tapText(t, 'Glass');
    expect(phone.style.tone, Tone.glass);
    final loud = phone.style.channel;
    await tapText(t, 'Vibrate');
    expect(phone.style.channel, isNot(loud));
    await tapText(t, 'Show on the lock screen');
    expect(phone.style.lockScreen, isFalse);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Glass'), findsOneWidget);
    await tapText(t, 'Notifications');
    expect(phone.active, isFalse);
    expect(find.textContaining('No reminders will arrive'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('reminder choices are kept on the phone', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const chosen = ReminderStyle(
      on: false,
      tone: Tone.clock,
      vibrate: false,
      lockScreen: false,
      hidePrices: true,
      usualMinute: 1200,
    );
    await chosen.write(prefs);
    final read = Reminders(prefs).style;
    expect(
      (read.on, read.tone, read.vibrate, read.lockScreen, read.hidePrices),
      (false, Tone.clock, false, false, true),
    );
    expect(read.usualMinute, 1200);
  });

  test('every sound and the version are where they should be', () {
    for (final tone in Tone.values) {
      if (tone.file case final f?) {
        expect(File('android_overlay/res/raw/$f.ogg').existsSync(), isTrue);
      }
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: ${Config.version}+'),
    );
  });

  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(360, 640), 1.3),
    (Size(411, 891), 2.0),
    (Size(800, 1280), 1.0),
  ]) {
    testWidgets('fits ${size.width.round()} wide at ${text}x text', (t) async {
      await open(
        t,
        size: size,
        text: text,
        items: [
          for (var i = 0; i < 6; i++)
            Subscription(
              id: AppStore.newId(),
              name: 'A subscription with quite a long name $i',
              amountMinor: 123456789,
              cycle: BillingCycle.weekly,
              anchor: today.add(Duration(days: i ~/ 2)),
              color: 0xFF111113,
            ),
        ],
      );
      expect(t.takeException(), isNull);
      for (final tab in ['Everything', 'Settings', 'Calendar']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: tab);
      }
      await t.tap(find.text('Settings').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Sound and lock screen'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tapText(t, 'Sound and lock screen');
      expect(t.takeException(), isNull, reason: 'Sound');
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Calendar').last);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Next month'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(find.byTooltip('Add a renewal').first);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
