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
      reminders: const [2880, 0],
    );

final _everyday = [
  _item('Gym', 149900, 20, neutralTile, ''),
  _item('Electricity', 184000, 23, neutralTile, ''),
  _item('Rent', 1800000, 24, neutralTile, ''),
  _item('Films', 64900, 28, neutralTile, ''),
  _item('Car loan', 1250000, 1, neutralTile, ''),
  _item('Music', 11900, 4, neutralTile, ''),
  _item('Health insurance', 1420000, 6, neutralTile, ''),
];

final _brands = [
  for (final (n, p, d) in [
    ('Netflix', 64900, 20),
    ('Spotify', 11900, 21),
    ('Figma', 125000, 22),
    ('Google One', 13000, 24),
    ('Amazon Prime', 149900, 26),
    ('Airtel Broadband', 99900, 28),
    ('Disney+ Hotstar', 29900, 29),
  ])
    _item(n, p, d, neutralTile, ''),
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

  Future<void> show(
    WidgetTester t,
    Widget page, {
    bool dark = false,
    bool settle = true,
  }) async {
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
          theme: buildTheme(
            dark ? Brightness.dark : Brightness.light,
            phone: true,
          ),
          home: page,
        ),
      ),
    );
    if (!settle) return;
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder what) async {
    await t.tap(what);
    await t.pumpAndSettle();
  }

  /// Pictures of something moving, at these milliseconds.
  Future<void> film(WidgetTester t, String name, List<int> at) async {
    var now = 0;
    for (final ms in at) {
      await t.pump(Duration(milliseconds: ms - now));
      now = ms;
      await _save(t, '${name}_${'$ms'.padLeft(4, '0')}');
    }
    await t.pumpAndSettle();
  }

  AppShell home(AppStore s) => AppShell(
    store: s,
    session: AppSession(s),
    reminders: Reminders(),
    today: _today,
  );

  testWidgets('opening, paying, keeping and cancelling', (t) async {
    await show(t, home(await store(t, _everyday)), settle: false);
    await film(t, 'open', [60, 180, 340, 520, 760, 1100]);
    await _save(t, 'home');
    await t.tap(find.text('Keep'));
    await t.pump();
    await film(t, 'keep', [120, 300, 450, 700, 1000, 1400, 1900]);
    await tap(t, find.text('Cancel'));
    await _save(t, 'cancel');
    await t.tap(find.text('I’ve cancelled it'));
    await t.pump();
    await film(t, 'gone', [300, 500, 800]);
    await _save(t, 'gone');
    await t.tap(find.textContaining('Next: '));
    await t.pump();
    await film(t, 'next', [150, 350, 700, 1100]);
    await tap(t, find.text('Keep'));
    await _save(t, 'calm');
    await t.tap(find.textContaining('See all'));
    await t.pump();
    await film(t, 'list', [300, 500, 700]);
    await _save(t, 'all');
    await tap(t, find.text('Rent'));
    await _save(t, 'one');
    await tap(t, find.text('Change the price or date'));
    await _save(t, 'form');
    await tap(t, find.text('Change the icon'));
    await _save(t, 'icons');
    await t.enterText(find.byType(TextField), 'net');
    await t.pumpAndSettle();
    await _save(t, 'icons_found');
  });

  testWidgets('logos', (t) async {
    await show(t, home(await store(t, _brands)));
    await _save(t, 'logos');
    await tap(t, find.textContaining('See all'));
    await _save(t, 'logos_all');
  });

  testWidgets('a bill', (t) async {
    await show(
      t,
      home(await store(t, [_item('Rent', 1800000, 18, neutralTile, '')])),
    );
    await _save(t, 'bill');
  });

  testWidgets('dark', (t) async {
    await show(t, home(await store(t, _everyday)), dark: true);
    await tap(t, find.textContaining('See all'));
    await _save(t, 'dark_all');
    await tap(t, find.text('Gym'));
    await _save(t, 'dark_one');
  });

  testWidgets('starting out', (t) async {
    await show(t, home(await store(t, [])));
    await _save(t, 'empty');
    await tap(t, find.text('Add what I pay for'));
    await tap(t, find.text('Rent'));
    await tap(t, find.text('Maintenance'));
    await _save(t, 'pick');
    await t.enterText(find.byType(TextField), 'loan');
    await t.pumpAndSettle();
    await _save(t, 'pick_loan');
    await tap(t, find.text('Car loan'));
    await tap(t, find.text('Add 3 prices'));
    await t.enterText(find.byType(TextField).last, '18000');
    await t.pumpAndSettle();
    await _save(t, 'add_form');
  });

  testWidgets('more options', (t) async {
    final s = await store(t, _everyday);
    await show(
      t,
      EditorPage(
        store: s,
        reminders: Reminders(),
        today: _today,
        existing: s.items[3],
      ),
    );
    await _save(t, 'editor');
    await tap(
      t,
      find.text('Add a logo').evaluate().isEmpty
          ? find.text('Change logo')
          : find.text('Add a logo'),
    );
    await _save(t, 'logo_picker');
  });

  for (final dark in [false, true]) {
    testWidgets('settings, dark: $dark', (t) async {
      final end = dark ? '_dark' : '';
      await show(t, home(await store(t, _everyday)), dark: dark);
      await tap(t, find.byTooltip('Settings'));
      await _save(t, 'settings$end');
      await tap(t, find.text('Sound and lock screen'));
      await _save(t, 'sound$end');
    });
  }

  testWidgets('sign in', (t) async {
    await show(t, SignInPage(session: AppSession(await store(t, []))));
    await _save(t, 'sign_in');
    await tap(t, find.text('Use my email'));
    await _save(t, 'sign_in_email');
  });
}
