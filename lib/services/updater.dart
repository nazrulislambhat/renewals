import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import 'phone.dart';

/// What changed in one version, from assets/whats_new.json.
class WhatsNew {
  const WhatsNew(this.version, this.sections);

  factory WhatsNew.fromJson(Map<String, dynamic> j) =>
      WhatsNew(j['version'] as String, [
        for (final (key, title) in const [
          ('added', 'New'),
          ('improved', 'Better'),
          ('fixed', 'Fixed'),
          ('removed', 'Removed'),
        ])
          if (j[key] case final List<dynamic> lines when lines.isNotEmpty)
            (title, lines.cast<String>()),
      ]);

  final String version;
  final List<(String, List<String>)> sections;

  /// The list that came with this copy of the app.
  static Future<List<WhatsNew>> installed() async =>
      parse(await rootBundle.loadString('assets/whats_new.json'), web: kIsWeb);

  /// Versions marked "web": true only changed the web app, so phones leave
  /// them out.
  static List<WhatsNew> parse(String text, {bool web = true}) => _all([
    for (final j in jsonDecode(text) as List<dynamic>)
      if (web || (j as Map<String, dynamic>)['web'] != true) j,
  ]);
  static List<WhatsNew> _all(Object? list) => [
    for (final j in list! as List<dynamic>)
      WhatsNew.fromJson(j as Map<String, dynamic>),
  ];
}

/// Whether version [a] is later than [b], as in 0.10.0 and 0.9.1.
bool isLater(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.split('.')) int.tryParse(p) ?? 0,
  ];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

/// A build that can be installed over this one.
class Update {
  const Update({
    required this.build,
    required this.version,
    required this.size,
    required this.url,
    required this.notes,
  });

  factory Update.parse(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    return Update(
      build: j['build'] as int,
      version: j['version'] as String,
      size: j['size'] as int,
      url: Uri.parse(j['url'] as String),
      notes: WhatsNew._all(j['notes']),
    );
  }

  final int build;
  final String version;
  final int size;
  final Uri url;
  final List<WhatsNew> notes;

  /// Everything since [installed], for people who skipped a few.
  List<WhatsNew> since(String installed) {
    final missed = [
      for (final n in notes)
        if (isLater(n.version, installed)) n,
    ];
    return missed.isEmpty ? notes.take(1).toList() : missed;
  }

  String get megabytes => '${(size / 1e6).round()} MB';
}

enum UpdateStep { idle, downloading, ready, failed }

/// Finds newer builds on GitHub and hands them to Android to install. Only in
/// copies installed from GitHub: the Play Store updates its own.
class Updater extends ChangeNotifier {
  Updater(this._prefs, {int? build, Future<String> Function()? feed})
    : _build = build ?? Config.build,
      _feed = feed ?? _download;

  final SharedPreferences _prefs;
  final int _build;
  final Future<String> Function() _feed;

  /// The newer build, if there is one.
  Update? available;
  UpdateStep step = UpdateStep.idle;
  double progress = 0;

  /// This is the first time a new build has been opened.
  bool justUpdated = false;
  bool _hidden = false;
  DateTime? _checked;

  /// Whether the banner should show.
  bool get wantsBanner => justUpdated || (available != null && !_hidden);

  Future<void> start() async {
    if (_build == 0) return;
    final last = _prefs.getInt('last_build');
    if (last != _build) {
      justUpdated = last != null && last < _build;
      await _prefs.setInt('last_build', _build);
    }
    unawaited(_tidy());
    // The phone may still be getting online.
    for (final wait in const [0, 5, 30, 120]) {
      await Future<void>.delayed(Duration(seconds: wait));
      if (_gone || await check()) return;
    }
  }

  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  /// Asks GitHub, at most every few hours unless someone taps. Returns false
  /// when there was no answer.
  Future<bool> check({bool now = false}) async {
    if (_build == 0 || step == UpdateStep.downloading) return true;
    final last = _checked;
    if (!now &&
        last != null &&
        DateTime.now().difference(last) < const Duration(hours: 6)) {
      return true;
    }
    try {
      final found = Update.parse(await _feed());
      _checked = DateTime.now();
      if (found.build <= _build) {
        available = null;
      } else if (found.build != available?.build) {
        available = found;
        step = UpdateStep.idle;
        _hidden = _prefs.getInt('update_later') == found.build;
        if (await _finished(found) != null) step = UpdateStep.ready;
      }
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Could not check for an update: $e');
      return false;
    }
  }

  /// Puts the banner away. The update stays in Settings.
  Future<void> dismiss() async {
    if (justUpdated) {
      justUpdated = false;
      notifyListeners();
      return;
    }
    _hidden = true;
    notifyListeners();
    if (available case final u?) await _prefs.setInt('update_later', u.build);
  }

  /// Downloads if needed, then opens Android's installer.
  Future<void> install() async {
    final update = available;
    if (update == null || step == UpdateStep.downloading) return;
    _hidden = false;
    try {
      var file = await _finished(update);
      if (file == null) {
        step = UpdateStep.downloading;
        progress = 0;
        notifyListeners();
        file = await _fetch(update);
      }
      step = await Phone.install(file.path)
          ? UpdateStep.ready
          : UpdateStep.failed;
    } catch (e) {
      debugPrint('Could not download the update: $e');
      step = UpdateStep.failed;
    }
    notifyListeners();
  }

  static Future<Directory> _folder() async {
    final dir = await Phone.filesDir();
    if (dir == null) throw const FileSystemException('No folder for updates');
    return Directory('$dir/updates').create(recursive: true);
  }

  Future<File> _place(Update u) async =>
      File('${(await _folder()).path}/tickpocket-${u.build}.apk');

  /// The downloaded file, if it is all there.
  Future<File?> _finished(Update u) async {
    try {
      final f = await _place(u);
      return f.existsSync() && f.lengthSync() == u.size ? f : null;
    } catch (_) {
      return null;
    }
  }

  Future<File> _fetch(Update u) async {
    final place = await _place(u);
    final part = File('${place.path}.part');
    final client = HttpClient()..connectionTimeout = _patience;
    final out = part.openWrite();
    try {
      final response = await (await client.getUrl(u.url)).close();
      if (response.statusCode != 200) {
        throw HttpException('Status ${response.statusCode}', uri: u.url);
      }
      var got = 0;
      var shown = 0;
      await for (final chunk in response.timeout(_patience)) {
        out.add(chunk);
        got += chunk.length;
        final percent = got * 100 ~/ u.size;
        if (percent != shown) {
          shown = percent;
          progress = (got / u.size).clamp(0, 1);
          notifyListeners();
        }
      }
      await out.close();
      if (got != u.size) throw HttpException('Only $got bytes', uri: u.url);
      return await part.rename(place.path);
    } finally {
      await out.close();
      client.close(force: true);
    }
  }

  static const _patience = Duration(seconds: 30);

  static Future<String> _download() async {
    final client = HttpClient()..connectionTimeout = _patience;
    try {
      return await () async {
        final request = await client.getUrl(Uri.parse(Config.updateFeed));
        final response = await request.close();
        if (response.statusCode != 200) {
          throw HttpException('Status ${response.statusCode}');
        }
        return response.transform(utf8.decoder).join();
      }().timeout(_patience);
    } finally {
      client.close(force: true);
    }
  }

  /// Removes downloads that are already installed.
  Future<void> _tidy() async {
    try {
      for (final f in (await _folder()).listSync().whereType<File>()) {
        final n = RegExp(r'tickpocket-(\d+)\.apk').firstMatch(f.path)?[1];
        if (n == null || int.parse(n) <= _build || f.path.endsWith('.part')) {
          await f.delete();
        }
      }
    } catch (e) {
      debugPrint('Could not tidy old updates: $e');
    }
  }
}
