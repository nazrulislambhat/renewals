import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/billing.dart';
import '../core/money.dart';
import 'remote.dart';

/// Offline-first store. Every change is saved on the phone first, then sent to
/// the account. Changes made offline wait in [_dirty] / [_deleted].
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {this.onChanged})
    : currency = Currency.parse(_prefs.getString('currency')),
      appearance = ValueNotifier(
        ThemeMode.values.asNameMap()[_prefs.getString('appearance')] ??
            ThemeMode.system,
      );

  final SharedPreferences _prefs;

  /// Called after the list changes, to reschedule reminders.
  final void Function(List<Subscription> items)? onChanged;

  Currency currency;

  /// Light, dark or whatever the phone uses.
  final ValueNotifier<ThemeMode> appearance;
  bool syncFailed = false;
  bool syncing = false;

  String? _userId;
  Remote? _remote;
  List<Subscription> _items = [];
  Set<String> _dirty = {};
  Set<String> _deleted = {};

  /// Items the database turned down. Kept on the phone and skipped until they
  /// are edited, so they can't hold up everything else.
  final Set<String> _refused = {};

  /// How many saved items couldn't be read, until the person has been told.
  int unreadable = 0;
  Future<void> _queue = Future.value();

  List<Subscription> get items => List.unmodifiable(_items);
  bool get hasUnsynced => _dirty.isNotEmpty || _deleted.isNotEmpty;

  List<Subscription> get refused => [
    for (final s in _items)
      if (_refused.contains(s.id)) s,
  ];

  static const _guest = 'guest';
  String get _scope => _userId ?? _guest;

  /// Switches to an account, or to on-device storage when [userId] is null.
  /// Anything added before signing in moves into the account.
  Future<void> open(String? userId, Remote? remote) async {
    _userId = userId;
    _remote = remote;
    final damaged = _read(_scope);
    if (damaged.isNotEmpty) {
      await _setAside(damaged);
      await _write();
    }
    if (userId != null) {
      final (guest, bad) = _decode(_prefs.getString('items_$_guest'));
      if (bad.isNotEmpty) await _setAside(bad);
      if (guest.isNotEmpty || bad.isNotEmpty) {
        // Fresh ids: the same phone may sign in to a second account later.
        final moved = [for (final s in guest) s.withId(newId())];
        _items = [..._items, ...moved];
        _dirty.addAll(moved.map((s) => s.id));
        await _write();
        await _prefs.remove('items_$_guest');
      }
    }
    _changed();
    // Saved items show at once; the network catches up behind them.
    unawaited(sync());
  }

  Future<void> save(Subscription s) async {
    _items = [
      for (final x in _items)
        if (x.id != s.id) x,
      s,
    ];
    if (_userId != null) _dirty.add(s.id);
    _refused.remove(s.id);
    await _write();
    _changed();
    unawaited(sync());
  }

  /// Fills in a logo found in the background, unless one was chosen meanwhile.
  Future<void> fillLogo(String id, String logo) async {
    final s = _find(id);
    if (s != null && s.logo.isEmpty) await save(s.withLogo(logo));
  }

  Future<void> delete(String id) async {
    _items = [
      for (final x in _items)
        if (x.id != id) x,
    ];
    _dirty.remove(id);
    _refused.remove(id);
    if (_userId != null) _deleted.add(id);
    await _write();
    _changed();
    unawaited(sync());
  }

  Future<void> setCurrency(Currency c) async {
    currency = c;
    _changed(); // Reminder texts include the price.
    await _prefs.setString('currency', c.name);
  }

  Future<void> setAppearance(ThemeMode mode) async {
    appearance.value = mode;
    await _prefs.setString('appearance', mode.name);
  }

  /// Removes this account's copy from the phone (sign out, account deletion).
  Future<void> forget(String userId) async {
    for (final k in ['items_', 'dirty_', 'deleted_', 'damaged_', 'unread_']) {
      await _prefs.remove('$k$userId');
    }
  }

  /// The person has seen the notice about unreadable items.
  Future<void> dismissUnreadable() async {
    unreadable = 0;
    notifyListeners();
    await _prefs.remove('unread_$_scope');
  }

  /// Runs one at a time, so an older pull can't overwrite a newer push.
  Future<void> sync() => _queue = _queue.then((_) => _syncOnce());

  Future<void> _syncOnce() async {
    final remote = _remote;
    final user = _userId;
    if (remote == null || user == null) return;
    bool switched() => _userId != user;

    syncing = true;
    notifyListeners();
    try {
      for (final id in _deleted.toList()) {
        await remote.delete(id);
        if (switched()) return;
        _deleted.remove(id);
      }
      for (final id in _dirty.toList()) {
        if (_refused.contains(id)) continue;
        final sent = _find(id);
        if (sent == null) {
          _dirty.remove(id);
          continue;
        }
        try {
          await remote.upsert(sent);
        } on ItemRefused catch (e) {
          if (switched()) return;
          debugPrint('The database refused an item: $e');
          if (identical(_find(id), sent)) _refused.add(id);
          continue;
        }
        if (switched()) return;
        // Edited again while sending: keep it queued.
        if (identical(_find(id), sent)) _dirty.remove(id);
      }
      final pulled = await remote.fetch();
      if (switched()) return;
      _items = [
        for (final s in pulled)
          if (!_dirty.contains(s.id) && !_deleted.contains(s.id)) s,
        for (final s in _items)
          if (_dirty.contains(s.id)) s,
      ];
      syncFailed = false;
      await _write();
      _changed();
    } catch (e) {
      if (switched()) return;
      debugPrint('Sync failed: $e');
      syncFailed = true;
      await _write();
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Subscription? _find(String id) {
    for (final s in _items) {
      if (s.id == id) return s;
    }
    return null;
  }

  void _changed() {
    notifyListeners();
    onChanged?.call(items);
  }

  /// Loads a scope and returns the text of any item that couldn't be read.
  List<String> _read(String scope) {
    final (items, damaged) = _decode(_prefs.getString('items_$scope'));
    _items = items;
    _refused.clear();
    unreadable = _prefs.getInt('unread_$scope') ?? 0;
    _dirty = {...?_prefs.getStringList('dirty_$scope')};
    _deleted = {...?_prefs.getStringList('deleted_$scope')};
    syncFailed = false;
    return damaged;
  }

  /// Keeps the original text of damaged items before anything is saved over
  /// it, so they can still be recovered.
  Future<void> _setAside(List<String> damaged) async {
    final scope = _scope;
    unreadable += damaged.length;
    await _prefs.setStringList('damaged_$scope', [
      ...?_prefs.getStringList('damaged_$scope'),
      ...damaged,
    ]);
    await _prefs.setInt('unread_$scope', unreadable);
  }

  Future<void> _write() async {
    final scope = _scope;
    final data = jsonEncode([for (final s in _items) s.toJson()]);
    final dirty = _dirty.toList();
    final deleted = _deleted.toList();
    await _prefs.setString('items_$scope', data);
    await _prefs.setStringList('dirty_$scope', dirty);
    await _prefs.setStringList('deleted_$scope', deleted);
  }

  /// Reads items one at a time, so a damaged one can't take the rest with it.
  static (List<Subscription>, List<String>) _decode(String? raw) {
    if (raw == null) return ([], []);
    final Object? all;
    try {
      all = jsonDecode(raw);
    } on FormatException {
      return ([], [raw]);
    }
    if (all is! List) return ([], [raw]);
    final items = <Subscription>[];
    final damaged = <String>[];
    for (final j in all) {
      try {
        items.add(Subscription.fromJson(j as Map<String, dynamic>));
      } catch (e) {
        debugPrint('Setting aside an unreadable item: $e');
        damaged.add(jsonEncode(j));
      }
    }
    return (items, damaged);
  }

  static final _random = Random.secure();

  /// Random UUID v4.
  static String newId() {
    final b = List.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }
}
