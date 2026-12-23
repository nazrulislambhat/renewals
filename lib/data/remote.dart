import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/billing.dart';

abstract interface class Remote {
  Future<List<Subscription>> fetch();
  Future<void> upsert(Subscription s);
  Future<void> delete(String id);
}

/// Row-level security limits every call to the signed-in user's rows, and the
/// database fills in user_id itself.
class SupabaseRemote implements Remote {
  SupabaseRemote(this._client);
  final SupabaseClient _client;

  static const _table = 'subscriptions';
  static const _timeout = Duration(seconds: 15);

  @override
  Future<List<Subscription>> fetch() async {
    final rows = await _client.from(_table).select().timeout(_timeout);
    return [for (final r in rows) Subscription.fromJson(r)];
  }

  @override
  Future<void> upsert(Subscription s) async {
    await _client.from(_table).upsert(s.toJson()).timeout(_timeout);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from(_table).delete().eq('id', id).timeout(_timeout);
  }
}
