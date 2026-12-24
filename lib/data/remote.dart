import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/billing.dart';

/// The database will never accept this item as it is, so trying again without
/// a change is pointless. Being offline or signed out is not this.
class ItemRefused implements Exception {
  const ItemRefused(this.reason);
  final String reason;

  @override
  String toString() => 'ItemRefused: $reason';
}

abstract interface class Remote {
  Future<List<Subscription>> fetch();
  Future<void> upsert(Subscription s);
  Future<void> delete(String id);

  /// The currency saved in the account, or null if there is none yet.
  Future<String?> fetchCurrency();
  Future<void> saveCurrency(String name);
}

/// Row-level security limits every call to the signed-in user's rows, and the
/// database fills in user_id itself.
class SupabaseRemote implements Remote {
  SupabaseRemote(this._client);
  final SupabaseClient _client;

  static const _table = 'subscriptions';
  static const _timeout = Duration(seconds: 15);

  /// Errors about the item itself: bad values (22), broken limits (23), not
  /// allowed (42501) and too large (413).
  static bool isRefusal(String? code) =>
      code != null &&
      (code == '42501' ||
          code == '413' ||
          (code.length == 5 &&
              (code.startsWith('22') || code.startsWith('23'))));

  @override
  Future<List<Subscription>> fetch() async {
    final rows = await _client.from(_table).select().timeout(_timeout);
    final out = <Subscription>[];
    for (final r in rows) {
      try {
        out.add(Subscription.fromJson(r));
      } catch (e) {
        // Left alone on the server; the rest of the list still arrives.
        debugPrint('Skipping an unreadable row: $e');
      }
    }
    return out;
  }

  @override
  Future<void> upsert(Subscription s) async {
    try {
      await _client.from(_table).upsert(s.toJson()).timeout(_timeout);
    } on PostgrestException catch (e) {
      if (isRefusal(e.code)) throw ItemRefused(e.message);
      rethrow;
    }
  }

  @override
  Future<void> delete(String id) async {
    await _client.from(_table).delete().eq('id', id).timeout(_timeout);
  }

  @override
  Future<String?> fetchCurrency() async {
    final row = await _client
        .from('settings')
        .select('currency')
        .maybeSingle()
        .timeout(_timeout);
    return row?['currency'] as String?;
  }

  @override
  Future<void> saveCurrency(String name) => _client
      .from('settings')
      .upsert({'user_id': _client.auth.currentUser!.id, 'currency': name})
      .timeout(_timeout);
}
