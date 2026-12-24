@Tags(['screenshots'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/auth/auth_pages.dart';
import 'package:tickpocket/auth/session.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/services/logos.dart';
import 'package:tickpocket/services/reminders.dart';
import 'package:tickpocket/ui/editor_page.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime.utc(2026, 12, 17);
final _shot = GlobalKey();

/// name, price in paise, day of the month, colour, logo
Subscription _item(String name, int price, int day, int color, String logo) =>
    Subscription(
      id: AppStore.newId(),
      name: name,
      amountMinor: price,
      cycle: BillingCycle.monthly,
      anchor: DateTime.utc(2026, 11, day),
      color: color,
      logo: logo,
      reminders: const [10080, 2880, 180],
    );

/// Everyday items with letter tiles, for pictures shown in public.
final _everyday = [
  _item('House rent', 1800000, 2, neutralTile, 'none'),
  _item('Broadband', 99900, 6, neutralTile, 'none'),
  _item('Gym', 150000, 18, neutralTile, 'none'),
  _item('Electricity', 164000, 21, neutralTile, 'none'),
  _item('Domain name', 109900, 24, neutralTile, 'none'),
  _item('Car insurance', 89000, 28, neutralTile, 'none'),
  _item('Newspaper', 32000, 28, neutralTile, 'none'),
];

final _brands = [
  for (final (n, p, d) in [
    ('Notion', 96000, 2),
    ('Google One', 13000, 6),
    ('Spotify', 11900, 18),
    ('Figma', 125000, 21),
    ('Dropbox', 99900, 24),
    ('Netflix', 64900, 28),
    ('Airtel Broadband', 99900, 28),
  ])
    _item(n, p, d, 0xFF111113, ''),
];

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(f['family'] as String);
    for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(a['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _save(WidgetTester t, String name) async {
  // Pictures decode outside the test's fake clock.
  await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  await t.pump();
  final box =
      _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2.625);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screenshots/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });
}

/// Tests normally draw shadows as solid blocks. Pictures should look real.
class _Binding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  _Binding();
  late SharedPreferences prefs;

  setUpAll(() async {
    await _loadFonts();
    await Logos.instance.load();
  });

  Future<AppStore> store(WidgetTester t, List<Subscription> items) async {
    SharedPreferences.setMockInitialValues({
      'items_guest': jsonEncode([for (final s in items) s.toJson()]),
    });
    prefs = await SharedPreferences.getInstance();
    final s = AppStore(prefs);
    await s.open(null, null);
    return s;
  }

  Future<void> show(WidgetTester t, Widget page, {bool dark = false}) async {
    t.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 2.625
      ..padding = const FakeViewPadding(top: 84, bottom: 42)
      ..viewPadding = const FakeViewPadding(top: 84, bottom: 42);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: _shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark ? Brightness.dark : Brightness.light),
          home: page,
        ),
      ),
    );
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await t.pumpAndSettle();
  }

  AppShell home(AppStore s) => AppShell(
    store: s,
    session: AppSession(s),
    reminders: Reminders(),
    today: _today,
  );

  testWidgets('home', (t) async {
    await show(t, home(await store(t, _everyday)));
    await _save(t, 'home');
    await t.tap(find.byTooltip('Next month'));
    await t.pump();
    await t.pump();
    for (final (i, ms) in [150, 100, 120, 120].indexed) {
      await t.pump(Duration(milliseconds: ms));
      await _save(t, 'turn_$i');
    }
    await t.pumpAndSettle();
    await _save(t, 'january');
  });

  testWidgets('home with logos', (t) async {
    await show(t, home(await store(t, _brands)));
    await _save(t, 'logos');
    await t.tap(find.byTooltip('Next month'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Previous month'));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 330));
    await _save(t, 'logos_turning_back');
    await t.pumpAndSettle();
  });

  testWidgets('dark', (t) async {
    await show(t, home(await store(t, _everyday)), dark: true);
    await _save(t, 'dark');
  });

  testWidgets('empty', (t) async {
    await show(t, home(await store(t, [])));
    await _save(t, 'empty');
  });

  testWidgets('editor', (t) async {
    final s = await store(t, _everyday);
    await show(
      t,
      EditorPage(
        store: s,
        reminders: Reminders(),
        today: _today,
        existing: _everyday[3],
      ),
    );
    await _save(t, 'editor');
    await t.drag(find.byType(ListView).first, const Offset(0, -452));
    await t.pumpAndSettle();
    await _save(t, 'editor_reminders');
    await t.drag(find.byType(ListView).first, const Offset(0, 452));
    await t.pumpAndSettle();
    await t.tap(find.text('Add a logo'));
    await t.pumpAndSettle();
    await _save(t, 'logo_picker');
  });

  testWidgets('settings', (t) async {
    final s = await store(t, _everyday);
    await show(t, home(s));
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    await _save(t, 'settings');
    await t.tap(find.text('Sound and lock screen'));
    await t.pumpAndSettle();
    await _save(t, 'sound');
    await t.drag(find.byType(ListView).last, const Offset(0, -900));
    await t.pumpAndSettle();
    await _save(t, 'sound_more');
  });

  testWidgets('settings, dark', (t) async {
    await show(t, home(await store(t, _brands)), dark: true);
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    await _save(t, 'settings_dark');
    await t.tap(find.text('Sound and lock screen'));
    await t.pumpAndSettle();
    await _save(t, 'sound_dark');
  });

  testWidgets('everything', (t) async {
    await show(t, home(await store(t, _brands)));
    await t.tap(find.text('Everything'));
    await t.pumpAndSettle();
    await _save(t, 'everything');
  });

  testWidgets('everything, for the store', (t) async {
    await show(t, home(await store(t, _everyday)));
    await t.tap(find.text('Everything'));
    await t.pumpAndSettle();
    await _save(t, 'everything_plain');
  });

  testWidgets('day sheet', (t) async {
    await show(t, home(await store(t, _brands)));
    await t.tap(find.bySemanticsLabel(RegExp('^Monday 28 December')));
    await t.pumpAndSettle();
    await _save(t, 'day');
  });

  testWidgets('sign in', (t) async {
    await show(t, SignInPage(session: AppSession(await store(t, []))));
    await _save(t, 'sign_in');
  });
}
