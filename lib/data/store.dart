import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/billing.dart';
import '../core/money.dart';
import 'remote.dart';

/// Offline-first store. Every change is saved on the phone first, then sent to
/// the account. Changes made offline wait in [_dirty] / [_deleted].
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {this.onChanged})
    : currency = Currency.parse(_prefs.getString('currency'));

  final SharedPreferences _prefs;

  /// Called after the list changes, to reschedule reminders.
  final void Function(List<Subscription> items)? onChanged;

  Currency currency;
  bool syncFailed = false;
  bool syncing = false;

  String? _userId;
  Remote? _remote;
  List<Subscription> _items = [];
  Set<String> _dirty = {};
  Set<String> _deleted = {};
  Future<void> _queue = Future.value();

  List<Subscription> get items => List.unmodifiable(_items);
  bool get hasUnsynced => _dirty.isNotEmpty || _deleted.isNotEmpty;

  static const _guest = 'guest';
  String get _scope => _userId ?? _guest;

  /// Switches to an account, or to on-device storage when [userId] is null.
  /// Anything added before signing in moves into the account.
  Future<void> open(String? userId, Remote? remote) async {
    _userId = userId;
    _remote = remote;
    _read(_scope);
    if (userId != null) {
      final guest = _decode(_prefs.getString('items_$_guest'));
      if (guest.isNotEmpty) {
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

  /// Removes this account's copy from the phone (sign out, account deletion).
  Future<void> forget(String userId) async {
    for (final k in ['items_', 'dirty_', 'deleted_']) {
      await _prefs.remove('$k$userId');
    }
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
        final sent = _find(id);
        if (sent == null) {
          _dirty.remove(id);
          continue;
        }
        await remote.upsert(sent);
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

  void _read(String scope) {
    _items = _decode(_prefs.getString('items_$scope'));
    _dirty = {...?_prefs.getStringList('dirty_$scope')};
    _deleted = {...?_prefs.getStringList('deleted_$scope')};
    syncFailed = false;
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

  static List<Subscription> _decode(String? raw) {
    if (raw == null) return [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          Subscription.fromJson(j as Map<String, dynamic>),
      ];
    } catch (e) {
      debugPrint('Ignoring unreadable cache: $e');
      return [];
    }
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
