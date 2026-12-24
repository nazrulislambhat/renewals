// The real app with a few items, for .github/workflows/device.yml. One of them
// has a reminder due in the next two minutes. Never part of the published app.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/main.dart' as app;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getString('items_guest') == null) {
    final now = DateTime.now();
    final soon = now.add(const Duration(minutes: 2));
    Subscription item(String name, int price, int days, List<int> reminders) =>
        Subscription(
          id: AppStore.newId(),
          name: name,
          amountMinor: price,
          cycle: BillingCycle.monthly,
          anchor: dateOnly(soon).add(Duration(days: days)),
          color: neutralTile,
          reminders: reminders,
          minuteOfDay: soon.hour * 60 + soon.minute,
        );
    await prefs.setString(
      'items_guest',
      jsonEncode([
        item('Figma', 125000, 2, [2880]).toJson(),
        item('Spotify', 11900, 5, [1440]).toJson(),
        item('Car insurance', 1420000, 9, [1440]).toJson(),
      ]),
    );
  }
  await app.main();
}
