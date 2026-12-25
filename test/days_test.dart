import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/auth/session.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/things.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/services/answers.dart';
import 'package:tickpocket/services/reminders.dart';
import 'package:tickpocket/ui/days/motion.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';

/// Stands in for Android's notification settings.
class _Phone extends Reminders {
  _Phone({this.broken = false}) {
    allowed = false;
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
  DateTime day(int n) => today.add(Duration(days: n));

  setUpAll(() async {
    Things.instance = Things.parse(
      File('assets/icons/things.json').readAsStringSync(),
    );
    // The real type: tests otherwise use one with every letter square, and
    // this screen is laid out by how wide its words are.
    for (final (family, file) in [
      ('Instrument Sans', 'InstrumentSans'),
      ('Rupee', 'Rupee'),
    ]) {
      final loader = FontLoader(family);
      for (final weight in [400, 500, 600, 700]) {
        final bytes = File('assets/fonts/$file-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }
  });

  Subscription item(
    String name,
    int inDays, {
    int price = 149900,
    BillingCycle cycle = BillingCycle.monthly,
  }) => Subscription(
    id: name,
    name: name,
    amountMinor: price,
    cycle: cycle,
    anchor: day(inDays),
    color: neutralTile,
    reminders: const [2880, 0],
  );

  Future<(AppStore, _Phone)> open(
    WidgetTester t, {
    List<Subscription> items = const [],
    Size size = const Size(390, 844),
    double text = 1,
    bool still = false,
    bool broken = false,
    bool dark = false,
  }) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance());
    await store.open(null, null);
    await store.saveAll(items);
    final phone = _Phone(broken: broken);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          dark ? Brightness.dark : Brightness.light,
          phone: true,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(text),
            disableAnimations: still,
          ),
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

  Future<void> tap(WidgetTester t, String s) async {
    // Rows below the edge of the screen aren't built until they are near.
    if (find.text(s).evaluate().isEmpty) {
      await t.scrollUntilVisible(
        find.text(s),
        150,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
    }
    await t.ensureVisible(find.text(s).last);
    await t.pumpAndSettle();
    await t.tap(find.text(s).last);
    await t.pumpAndSettle();
  }

  for (final broken in [false, true]) {
    testWidgets('adding a few things, ${broken ? 'no answer' : 'asked'}', (
      t,
    ) async {
      final (store, phone) = await open(t, broken: broken);
      await tap(t, 'Add what I pay for');
      await tap(t, 'Rent');
      await t.enterText(find.byType(TextField), 'dog walker');
      await t.pumpAndSettle();
      await tap(t, 'Dog walker');
      await tap(t, 'Add 2 prices');

      expect(find.text('1 of 2'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '18000');
      await t.pumpAndSettle();
      expect(find.text('18,000'), findsOneWidget);
      await tap(t, 'Year');
      await tap(t, 'Next: Dog walker');
      await tap(t, 'Have you paid?');
      await tap(t, 'Add without a price');

      final rent = store.find(
        store.items.singleWhere((s) => s.name == 'Rent').id,
      )!;
      expect(rent.amountMinor, 1800000);
      expect(rent.cycle, BillingCycle.yearly);
      expect(rent.reminders, [10080, 2880, 0]);
      expect(rent.askChoice, isNull);
      final dog = store.items.singleWhere((s) => s.name == 'Dog walker');
      expect(dog.ask, Ask.pay);
      expect(phone.asked, broken ? 0 : 1);
      expect(find.text('See all 2'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  for (final still in [false, true]) {
    testWidgets('pay, keep and cancel${still ? ' without motion' : ''}', (
      t,
    ) async {
      final (store, _) = await open(
        t,
        still: still,
        items: [
          item('Rent', 1, price: 1800000),
          item('Gym', 3),
          item('Music', 5, price: 11900),
        ],
      );
      expect(find.text('Rent is due'), findsOneWidget);
      expect(find.text('day until'), findsOneWidget);
      await tap(t, 'Paid');
      expect(store.find('Rent')!.decision, Decision.paid);
      expect(find.text('Gym takes'), findsOneWidget);
      expect(find.text('₹17,988 a year. Still using it?'), findsOneWidget);

      await tap(t, 'Cancel');
      expect(store.find('Gym')!.decision, Decision.cancelling);
      expect(find.textContaining('cancel my gym subscription'), findsOneWidget);
      await tap(t, 'I’ve cancelled it');
      expect(find.text('₹17,988'), findsOneWidget);
      expect(store.find('Gym')!.cancelled, isTrue);
      await tap(t, 'Next: Music');

      expect(find.text('Music takes'), findsOneWidget);
      await tap(t, 'Keep');
      expect(store.find('Music')!.decision, Decision.keep);
      expect(find.text('You’re keeping it. Nothing to do.'), findsOneWidget);
      expect(find.textContaining('Then Rent'), findsOneWidget);
      expect(find.text('See all 2'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('undo, and asking again tomorrow', (t) async {
    final (store, _) = await open(t, items: [item('Gym', 3)]);
    await tap(t, 'Cancel');
    await tap(t, 'Remind me tomorrow');
    expect(find.text('We’ll ask you again tomorrow.'), findsOneWidget);
    expect(store.find('Gym')!.askOn, day(1));

    await tap(t, 'See all 1');
    await tap(t, 'Gym');
    await tap(t, 'It’s cancelled');
    await tap(t, 'Undo');
    expect(store.find('Gym')!.decision, Decision.none);
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    expect(find.text('Not decided'), findsOneWidget);
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    expect(find.text('Gym takes'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a late bill, its reminders, price and deleting it', (t) async {
    final late = item(
      'Rent',
      -2,
      price: 1800000,
    ).decided(Decision.later, day(-2), day(-1));
    final (store, _) = await open(t, items: [late]);
    expect(find.text('days since'), findsOneWidget);
    expect(find.text('Rent was due'), findsOneWidget);
    await tap(t, 'See all 1');
    expect(find.text('Late'), findsOneWidget);
    await tap(t, 'Rent');
    await tap(t, '7 days');
    expect(store.find('Rent')!.reminders, [10080, 2880, 0]);
    await tap(t, 'Change the price or date');
    await t.enterText(find.byType(TextField), '19500.50');
    await tap(t, 'Save');
    final s = store.find('Rent')!;
    expect(s.amountMinor, 1950050);
    expect(s.decision, Decision.later, reason: 'only the price changed');
    await tap(t, 'Change the price or date');
    await tap(t, 'More options');
    expect(find.text('Edit renewal'), findsOneWidget);
    await t.tap(find.byTooltip('Delete'));
    await t.pumpAndSettle();
    await tap(t, 'Delete');
    expect(store.items, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('picking another icon', (t) async {
    final (store, _) = await open(t, items: [item('Thing', 3)]);
    await tap(t, 'See all 1');
    await tap(t, 'Thing');
    await tap(t, 'Change the price or date');
    await tap(t, 'Change the icon');
    await t.enterText(find.byType(TextField), 'electricity');
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Electricity'));
    await t.pumpAndSettle();
    await tap(t, 'Save');
    expect(store.find('Thing')!.logo, 'icon:lightning');
    expect(t.takeException(), isNull);
  });

  testWidgets('Cancel on a reminder opens how to cancel', (t) async {
    final (_, phone) = await open(t, items: [item('Rent', 1), item('Gym', 3)]);
    phone.opened.value = (sub: 'Gym', cancel: true);
    await t.pumpAndSettle();
    expect(find.textContaining('Cancel Gym'), findsOneWidget);
    expect(phone.opened.value, isNull);
  });

  test('answers from notifications are brought in once', () async {
    SharedPreferences.setMockInitialValues({});
    var waiting = [
      Answer('Rent', Decision.paid, day(1)),
      Answer('Gone', Decision.keep, day(1)),
    ];
    final store = AppStore(
      await SharedPreferences.getInstance(),
      answers: () async => (waiting, () async => waiting = []),
    );
    await store.open(null, null);
    expect(waiting, isEmpty);
    waiting = [Answer('Rent', Decision.paid, day(1))];
    await store.saveAll([item('Rent', 1)]);
    await store.catchUp();
    expect(store.find('Rent')!.decision, Decision.paid);
    expect(waiting, isEmpty);
    final a = Answer('Rent', Decision.later, day(1), day(2));
    expect(Answer.parse(a.toJson())!.again, day(2));
  });

  test('every icon ends at rest, whatever it does on the way', () {
    for (final icon in Things.instance.paths.keys) {
      final m = Moves.enter(icon);
      final end = m.at(1);
      expect((end.x, end.y, end.wide, end.tall, end.opacity), (0, 0, 1, 1, 1));
      expect(end.turn % 360, 0);
      expect(end.spin % 360, 0);
    }
  });

  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(360, 640), 1.3),
    (Size(411, 891), 2.0),
    (Size(844, 390), 1.0),
    (Size(915, 412), 1.3),
    (Size(800, 1280), 1.0),
  ]) {
    testWidgets('fits ${size.width.round()} by ${size.height.round()} at '
        '${text}x text', (t) async {
      Future<void> check(String where) async {
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: where);
      }

      const long = 'A subscription with quite a long name';
      final (store, _) = await open(t, size: size, text: text);
      await check('empty');
      await store.saveAll([
        for (var i = 0; i < 6; i++)
          item('$long $i', i * i * 5, price: 123456789),
        item('Gym', 3),
        item('Rent', 4),
      ]);
      await check('today');
      await tap(t, 'See all 8');
      await check('all');
      await tap(t, 'Gym');
      await check('one');
      await tap(t, 'Change the price or date');
      await check('form');
      await tap(t, 'Change the icon');
      await check('icons');
      for (var i = 0; i < 3; i++) {
        await t.tap(find.byTooltip('Back').last);
        await check('back $i');
      }
      await t.tap(find.byTooltip('Add a payment').last);
      await check('pick');
      await t.tap(find.byTooltip('Back').last);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Back').last);
      await check('home again');
      await tap(t, 'Cancel');
      await check('cancel');
      await tap(t, 'I’ve cancelled it');
      await check('gone');
      await tap(t, 'Next: Gym');
      await check('next');
      await t.tap(find.byTooltip('Settings'));
      await check('settings');
    });
  }
}
