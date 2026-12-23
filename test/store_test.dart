import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/data/remote.dart';
import 'package:tickpocket/data/store.dart';

Subscription _item(String name) => Subscription(
  id: AppStore.newId(),
  name: name,
  amountMinor: 100,
  cycle: BillingCycle.monthly,
  anchor: DateTime.utc(2026, 12, 21),
  color: 0xFF111113,
);

class _FakeRemote implements Remote {
  _FakeRemote({this.refuses = const {}, this.offline = false});
  final Set<String> refuses;
  bool offline;
  final rows = <String, Subscription>{};
  var tries = 0;

  @override
  Future<List<Subscription>> fetch() async {
    if (offline) throw Exception('offline');
    return rows.values.toList();
  }

  @override
  Future<void> upsert(Subscription s) async {
    if (offline) throw Exception('offline');
    tries++;
    if (refuses.contains(s.name)) throw const ItemRefused('too long');
    rows[s.id] = s;
  }

  @override
  Future<void> delete(String id) async => rows.remove(id);
}

Future<(AppStore, SharedPreferences)> _store(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  return (AppStore(prefs), prefs);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one damaged item does not take the others with it', () async {
    final raw = [
      for (var i = 0; i < 9; i++) _item('Item $i').toJson(),
      {'id': 'x', 'name': 'Broken', 'anchor_date': 'not a date'},
    ];
    final (store, prefs) = await _store({'items_guest': jsonEncode(raw)});
    await store.open(null, null);
    expect(store.items, hasLength(9));
    expect(store.unreadable, 1);

    // Saving must not lose the original of the damaged one.
    await store.save(_item('New'));
    expect(prefs.getStringList('damaged_guest')!.single, contains('Broken'));

    // Opening again neither repeats it nor forgets to mention it.
    final again = AppStore(prefs);
    await again.open(null, null);
    expect(again.items, hasLength(10));
    expect(again.unreadable, 1);
    expect(prefs.getStringList('damaged_guest'), hasLength(1));
    await again.dismissUnreadable();
    expect(again.unreadable, 0);
  });

  test('text that is not a list at all is kept too', () async {
    final (store, prefs) = await _store({'items_guest': '[{"id":'});
    await store.open(null, null);
    await store.save(_item('New'));
    expect(prefs.getStringList('damaged_guest'), ['[{"id":']);
    expect(store.items, hasLength(1));
  });

  test('a refused item does not stop the rest from syncing', () async {
    final (store, _) = await _store({});
    final remote = _FakeRemote(refuses: {'Bad'}, offline: true);
    await store.open('me', remote);
    await store.save(_item('Bad'));
    await store.save(_item('Good'));
    await store.sync();
    expect(store.syncFailed, isTrue);

    remote.offline = false;
    final elsewhere = _item('From my other phone');
    remote.rows[elsewhere.id] = elsewhere;
    await store.sync();
    expect(store.syncFailed, isFalse);
    expect(remote.rows.values.map((s) => s.name), contains('Good'));
    expect(store.items.map((s) => s.name), contains('From my other phone'));
    expect(store.refused.single.name, 'Bad');
    expect(store.hasUnsynced, isTrue);

    // Not sent again until it is edited.
    final before = remote.tries;
    await store.sync();
    expect(remote.tries, before);
    final bad = store.refused.single;
    await store.save(Subscription.fromJson({...bad.toJson(), 'name': 'Fixed'}));
    await store.sync();
    expect(store.refused, isEmpty);
    expect(remote.rows[bad.id]!.name, 'Fixed');
    expect(store.hasUnsynced, isFalse);
  });

  test('items added before signing in move into the account', () async {
    final (store, prefs) = await _store({
      'items_guest': jsonEncode([_item('Rent').toJson()]),
    });
    final remote = _FakeRemote();
    await store.open('me', remote);
    await store.sync();
    expect(remote.rows.values.single.name, 'Rent');
    expect(prefs.getString('items_guest'), isNull);
  });

  test('which database errors are about the item itself', () {
    expect(SupabaseRemote.isRefusal('23514'), isTrue);
    expect(SupabaseRemote.isRefusal('22001'), isTrue);
    expect(SupabaseRemote.isRefusal('42501'), isTrue);
    expect(SupabaseRemote.isRefusal('PGRST301'), isFalse); // Signed out.
    expect(SupabaseRemote.isRefusal('503'), isFalse);
    expect(SupabaseRemote.isRefusal(null), isFalse);
  });
}
