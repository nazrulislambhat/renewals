import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/billing.dart';
import '../core/money.dart';
import '../services/answers.dart';
import 'remote.dart';

/// Offline-first store. Every change is saved on the phone first, then sent to
/// the account. Changes made offline wait in [_dirty] / [_deleted].
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {this.onChanged, this.answers})
    : currency = Currency.parse(_prefs.getString('currency')),
      appearance = ValueNotifier(
        ThemeMode.values.asNameMap()[_prefs.getString('appearance')] ??
            ThemeMode.system,
      );

  final SharedPreferences _prefs;

  /// Called after the list changes, to reschedule reminders.
  final void Function(List<Subscription> items)? onChanged;

  /// Where answers given on notifications wait.
  final Future<(List<Answer>, Future<void> Function())> Function()? answers;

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

  /// The currency was changed here and the account doesn't know yet.
  bool _currencyDirty = false;
  Timer? _retry;
  var _failures = 0;

  /// Items the database turned down. Kept on the phone and skipped until they
  /// are edited, so they can't hold up everything else.
  final Set<String> _refused = {};

  /// The list is complete: there is no account, or its items have arrived.
  bool get complete => _ready && (_remote == null || _pulled);
  bool _ready = false;
  bool _pulled = false;

  /// Whether this phone or browser has offered to add several things at once.
  bool get offeredSeveral => _prefs.getBool('offered_several') ?? false;
  Future<void> markOfferedSeveral() => _prefs.setBool('offered_several', true);

  /// How many saved items couldn't be read, until the person has been told.
  int unreadable = 0;
  Future<void> _queue = Future.value();

  List<Subscription> get items => List.unmodifiable(_items);
  bool get hasUnsynced =>
      _dirty.isNotEmpty || _deleted.isNotEmpty || _currencyDirty;

  List<Subscription> get refused => [
    for (final s in _items)
      if (_refused.contains(s.id)) s,
  ];

  static const _guest = 'guest';
  String get _scope => _userId ?? _guest;

  /// Switches to an account, or to on-device storage when [userId] is null.
  /// Anything added before signing in moves into the account.
  Future<void> open(String? userId, Remote? remote) async {
    _retry?.cancel();
    _failures = 0;
    _ready = _pulled = false;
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
    _ready = true;
    await _takeAnswers();
    _changed();
    // Saved items show at once; the network catches up behind them.
    unawaited(sync());
  }

  /// Brings in what was answered on notifications while the app was closed.
  Future<void> catchUp() async {
    if (_ready && await _takeAnswers()) _changed();
  }

  Future<bool> _takeAnswers() async {
    try {
      final waiting = await answers?.call();
      if (waiting == null || waiting.$1.isEmpty) return false;
      for (final a in waiting.$1) {
        final s = _find(a.sub);
        if (s == null || s.cancelled) continue;
        final next = s
            .decided(a.decision, a.on, a.again)
            .editedOn(_editTime(s.id));
        _items = [
          for (final x in _items)
            if (x.id == a.sub) next else x,
        ];
        if (_userId != null) _dirty.add(a.sub);
      }
      await _write();
      await waiting.$2();
      return true;
    } catch (e) {
      debugPrint('Could not bring in answers: $e');
      return false;
    }
  }

  /// Records an answer about the payment on [on], to ask [again] another day.
  Future<void> decide(
    String id,
    Decision d, [
    DateTime? on,
    DateTime? again,
  ]) async {
    final s = _find(id);
    if (s != null) await save(s.decided(d, on, again));
  }

  Subscription? find(String id) => _find(id);

  /// Whether this is the first look at the app on [day].
  bool firstLook(DateTime day) {
    if (_prefs.getString('last_look') == isoDate(day)) return false;
    unawaited(_prefs.setString('last_look', isoDate(day)));
    return true;
  }

  Future<void> save(Subscription s) => _save(s.editedOn(_editTime(s.id)));

  /// Now, but always later than the last edit, even if this phone's clock is
  /// slow. Otherwise the change would look old and be ignored.
  DateTime _editTime(String id) {
    final now = DateTime.now().toUtc();
    final last = _find(id)?.editedAt;
    return last == null || now.isAfter(last)
        ? now
        : last.add(const Duration(milliseconds: 1));
  }

  Future<void> _save(Subscription s) async {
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

  /// Adds new items together, so they are written and sent once.
  Future<void> saveAll(List<Subscription> added) async {
    final now = DateTime.now().toUtc();
    _items = [..._items, for (final s in added) s.editedOn(now)];
    if (_userId != null) _dirty.addAll(added.map((s) => s.id));
    await _write();
    _changed();
    unawaited(sync());
  }

  /// Fills in a logo found in the background, unless one was chosen meanwhile.
  Future<void> fillLogo(String id, String logo) async {
    final s = _find(id);
    // Not an edit by the person, so it keeps its time and can't beat one.
    if (s != null && s.logo.isEmpty) await _save(s.withLogo(logo));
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
    if (_userId != null) _currencyDirty = true;
    _changed(); // Reminder texts include the price.
    await _prefs.setString('currency', c.name);
    await _write();
    unawaited(sync());
  }

  Future<void> setAppearance(ThemeMode mode) async {
    appearance.value = mode;
    await _prefs.setString('appearance', mode.name);
  }

  /// Removes this account's copy from the phone (sign out, account deletion).
  Future<void> forget(String userId) async {
    for (final k in [
      'items_',
      'dirty_',
      'deleted_',
      'currency_dirty_',
      'damaged_',
      'unread_',
    ]) {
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
      final newCurrency = await _syncCurrency(remote, switched);
      if (switched()) return;
      final pulled = await remote.fetch();
      if (switched()) return;
      if (newCurrency != null && !_currencyDirty) {
        currency = newCurrency;
        await _prefs.setString('currency', newCurrency.name);
        if (switched()) return;
      }
      _items = [
        for (final s in pulled)
          if (!_dirty.contains(s.id) && !_deleted.contains(s.id)) s,
        for (final s in _items)
          if (_dirty.contains(s.id)) s,
      ];
      _pulled = true;
      syncFailed = false;
      _failures = 0;
      await _write();
      _changed();
    } catch (e) {
      if (switched()) return;
      debugPrint('Sync failed: $e');
      syncFailed = true;
      _tryLater();
      await _write();
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// Sends a change made here, or returns the account's currency if it differs.
  /// A new account takes the one already in use on this phone.
  Future<Currency?> _syncCurrency(
    Remote remote,
    bool Function() switched,
  ) async {
    final saved = _currencyDirty ? null : await remote.fetchCurrency();
    if (switched()) return null;
    if (saved == null) {
      final sent = currency;
      await remote.saveCurrency(sent.name);
      if (!switched() && currency == sent) _currencyDirty = false;
      return null;
    }
    final theirs = Currency.parse(saved);
    return theirs == currency ? null : theirs;
  }

  /// Tries again by itself: after 15 seconds, then less and less often.
  void _tryLater() {
    _retry?.cancel();
    final wait = Duration(seconds: 15 << min(_failures++, 5));
    _retry = Timer(wait, () => unawaited(sync()));
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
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
    _currencyDirty = _prefs.getBool('currency_dirty_$scope') ?? false;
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
    try {
      await _writeAll();
    } catch (e) {
      // Browsers give a website little room. The account still gets the change.
      if (!kIsWeb || _userId == null) rethrow;
      debugPrint('Could not keep a copy in this browser: $e');
    }
  }

  Future<void> _writeAll() async {
    final scope = _scope;
    final data = jsonEncode([for (final s in _items) s.toJson()]);
    final dirty = _dirty.toList();
    final deleted = _deleted.toList();
    final currencyDirty = _currencyDirty;
    await _prefs.setString('items_$scope', data);
    await _prefs.setStringList('dirty_$scope', dirty);
    await _prefs.setStringList('deleted_$scope', deleted);
    await _prefs.setBool('currency_dirty_$scope', currencyDirty);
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
