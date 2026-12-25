import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/billing.dart';

/// Something answered on a notification. Android handles those with the app
/// closed, so they wait here until the app is next opened.
class Answer {
  const Answer(this.sub, this.decision, this.on, [this.again]);
  final String sub;
  final Decision decision;
  final DateTime on;
  final DateTime? again;

  static Answer? parse(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return Answer(
        j['sub'] as String,
        Decision.parse(j['decision'] as String),
        dateOnly(DateTime.parse(j['on'] as String)),
        j['again'] == null
            ? null
            : dateOnly(DateTime.parse(j['again'] as String)),
      );
    } catch (e) {
      debugPrint('Skipping an unreadable answer: $e');
      return null;
    }
  }

  String toJson() => jsonEncode({
    'sub': sub,
    'decision': decision.name,
    'on': isoDate(on),
    if (again case final day?) 'again': isoDate(day),
  });
}

abstract final class Answers {
  static const _key = 'answers';

  static Future<void> add(Answer a) async {
    final saved = SharedPreferencesAsync();
    await saved.setStringList(_key, [
      ...?await saved.getStringList(_key),
      a.toJson(),
    ]);
  }

  /// Everything waiting, oldest first. [done] removes them once they are saved.
  static Future<(List<Answer>, Future<void> Function() done)> waiting() async {
    if (kIsWeb) return (const <Answer>[], () async {});
    final saved = SharedPreferencesAsync();
    final raw = await saved.getStringList(_key) ?? const <String>[];
    return (
      [for (final r in raw) ?Answer.parse(r)],
      () async {
        final now = await saved.getStringList(_key) ?? const <String>[];
        // One may have been added meanwhile.
        await saved.setStringList(_key, now.skip(raw.length).toList());
      },
    );
  }
}
