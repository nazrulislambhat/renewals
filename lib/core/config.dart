/// Public client values, safe to ship and commit: the database is protected by
/// row-level security, not by hiding them. Override with --dart-define.
class Config {
  /// Same as in pubspec.yaml; a test checks that.
  static const version = '0.7.0';

  /// The number of the published build, or 0 when built by hand.
  static const build = int.fromEnvironment('BUILD');

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://zubloqneuqllntpllfod.supabase.co',
  );
  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_4lO2zHdQQW02DZOZOJlmUA_HxXKsZ8O',
  );
  static const googleSignIn = bool.fromEnvironment('GOOGLE_SIGN_IN');

  static bool get hasBackend => supabaseUrl != '' && supabaseKey != '';

  /// Must match the intent filter in tool/setup_android.py and the redirect
  /// URL allowed in Supabase.
  static const authRedirect = 'com.stacknothing.tickpocket://login-callback';
}
