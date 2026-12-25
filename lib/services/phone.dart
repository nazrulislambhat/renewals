import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The few things only Android can do. Answered by MainActivity.kt.
abstract final class Phone {
  static const _channel = MethodChannel('tickpocket/phone');

  static Future<T?> _ask<T>(String method, [Object? argument]) async {
    try {
      return await _channel.invokeMethod<T>(method, argument);
    } catch (e) {
      debugPrint('$method failed: $e');
      return null;
    }
  }

  /// Plays a sound file at notification volume, or the phone's own when null.
  static Future<void> play(String? sound) => _ask<bool>('play', sound);
  static Future<void> stop() => _ask<void>('stop');

  /// Where the app may keep its own files.
  static Future<String?> filesDir() => _ask<String>('filesDir');

  /// Opens Android's installer. It asks before replacing the app.
  static Future<bool> install(String path) async =>
      await _ask<bool>('install', path) ?? false;

  /// Lets someone send a message with any app they have.
  static Future<bool> share(String text) async =>
      await _ask<bool>('share', text) ?? false;

  /// Android's notification settings for this app.
  static Future<void> openSettings() => _ask<void>('openSettings');
}
