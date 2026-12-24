import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../data/remote.dart';
import '../data/store.dart';

enum Stage { loading, signedOut, newPassword, ready }

/// Decides which screen to show and keeps the store on the right account.
class AppSession extends ChangeNotifier {
  AppSession(this._store);

  final AppStore _store;
  StreamSubscription<AuthState>? _sub;

  Stage stage = Stage.loading;
  String? _opened;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  User? get user => Config.hasBackend ? _auth.currentUser : null;
  bool get isGuest => user == null;

  Future<void> start() async {
    if (!Config.hasBackend) {
      await _openGuest();
      return;
    }
    _sub = _auth.onAuthStateChange.listen(
      (e) => unawaited(_onAuth(e.event)),
      onError: (Object e) {
        // An expired email link, or a refresh attempted while offline.
        debugPrint('Auth: $e');
        if (stage == Stage.loading) unawaited(_onAuth(null));
      },
    );
  }

  Future<void> _onAuth(AuthChangeEvent? event) async {
    if (event == AuthChangeEvent.passwordRecovery) {
      _set(Stage.newPassword);
      return;
    }
    final id = _auth.currentUser?.id;
    if (id != null) {
      // Stay on the new-password screen until it is finished.
      if (stage == Stage.newPassword && event != AuthChangeEvent.userUpdated) {
        return;
      }
      if (_opened != id) {
        _opened = id;
        await _store.open(id, SupabaseRemote(Supabase.instance.client));
      }
      _set(Stage.ready);
    } else if (kIsWeb) {
      // Browsers clear what a website saves, so the web needs an account.
      _opened = null;
      _set(Stage.signedOut);
    } else if (stage != Stage.signedOut) {
      // No account needed: the app opens straight to the calendar.
      await _openGuest();
    }
  }

  Future<void> _openGuest() async {
    _opened = null;
    await _store.open(null, null);
    _set(Stage.ready);
  }

  void _set(Stage s) {
    stage = s;
    notifyListeners();
  }

  Future<void> continueAsGuest() => _openGuest();

  /// From guest mode back to the sign-in screen. Guest items stay on the phone
  /// and move into the account after signing in.
  Future<void> goToSignIn() async => _set(Stage.signedOut);

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithPassword(email: email, password: password);
  }

  /// Returns true when the address must be confirmed by email first.
  Future<bool> signUp(String email, String password) async {
    final r = await _auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: Config.authRedirect,
    );
    return r.session == null;
  }

  Future<void> signInWithGoogle() async {
    await _auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: Config.authRedirect,
    );
  }

  Future<void> sendReset(String email) =>
      _auth.resetPasswordForEmail(email, redirectTo: Config.authRedirect);

  Future<void> setPassword(String password) =>
      _auth.updateUser(UserAttributes(password: password));

  Future<void> signOut() async {
    final id = user?.id;
    // Local scope works offline and leaves other devices signed in.
    await _auth.signOut(scope: SignOutScope.local);
    if (id != null) await _store.forget(id);
  }

  Future<void> deleteAccount() async {
    final id = user?.id;
    await Supabase.instance.client.rpc<void>('delete_own_account');
    try {
      await _auth.signOut(scope: SignOutScope.local);
    } on AuthException {
      // The account no longer exists, so the server may reject this.
    }
    if (id != null) await _store.forget(id);
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }
}

String authMessage(Object e) {
  if (e is AuthRetryableFetchException) {
    return 'No connection. Check your internet and try again.';
  }
  if (e is AuthException) {
    return switch (e.code) {
      'invalid_credentials' => "That email and password don't match.",
      'email_not_confirmed' => 'Confirm your email first. Check your inbox.',
      'user_already_exists' ||
      'email_exists' => 'You already have an account. Sign in instead.',
      'weak_password' => 'Choose a stronger password.',
      'same_password' => 'Choose a password you have not used before.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Too many tries. Wait a few minutes and try again.',
      _ => e.message,
    };
  }
  return 'Something went wrong. Check your internet and try again.';
}
