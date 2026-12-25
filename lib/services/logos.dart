import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/billing.dart';
import '../core/brands.dart';
import '../core/logo_fit.dart';
import '../core/things.dart';

/// What a subscription's `logo` field can hold.
///
/// ''            automatic, from the name
/// 'none'        always the letter tile
/// 'brand:slug'  picked from the catalogue
/// 'icon:name'   an everyday icon, see core/things.dart
/// 'img:base64'  a fitted PNG, uploaded or from a website
abstract final class LogoRef {
  static const auto = '';
  static const none = 'none';
  static String brand(Brand b) => 'brand:${b.slug}';
  static String icon(String name) => 'icon:$name';
  static String image(Uint8List png) => 'img:${base64Encode(png)}';

  /// Matches the limit in the database.
  static const maxLength = 200000;
}

class LogoException implements Exception {
  const LogoException(this.message);
  final String message;
}

class Logos {
  Logos._();
  static final instance = Logos._();

  BrandIndex index = BrandIndex.empty;

  Future<void> load() async {
    index = BrandIndex.parse(
      await rootBundle.loadString('assets/logos/brands.tsv', cache: false),
    );
    Things.instance = Things.parse(
      await rootBundle.loadString('assets/icons/things.json', cache: false),
    );
  }

  /// The catalogue logo for an item, when it has one.
  Brand? brandFor(String logo, String name) {
    if (logo == LogoRef.auto) {
      final b = index.match(name);
      return b?.kind == BrandKind.web ? null : b;
    }
    if (logo.startsWith('brand:')) return index.bySlug(logo.substring(6));
    return null;
  }

  // Decoding base64 on every frame of a page turn would be wasteful.
  final _bytes = <String, Uint8List>{};

  Uint8List? imageFor(String logo) {
    if (!logo.startsWith('img:')) return null;
    final known = _bytes[logo];
    if (known != null) return known;
    if (_bytes.length > 200) _bytes.clear();
    try {
      return _bytes[logo] = base64Decode(logo.substring(4));
    } on FormatException {
      return null;
    }
  }

  /// Fits any picture the phone can open onto a square tile.
  Future<String> fit(Uint8List file) async {
    ui.Image? source;
    try {
      source = await _decode(file);
      final data = await source.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final f = LogoFit.of(
        data!.buffer.asUint8List(),
        source.width,
        source.height,
      );
      // Detailed photos make big PNGs, so step down until it fits.
      for (final side in [160, 120, 88]) {
        final ref = LogoRef.image(await _draw(source, f, side.toDouble()));
        if (ref.length <= LogoRef.maxLength) return ref;
      }
      throw const LogoException('That picture is too detailed. Try another.');
    } on LogoException {
      rethrow;
    } catch (e) {
      debugPrint('Logo: $e');
      throw const LogoException("That picture couldn't be opened. Try a PNG.");
    } finally {
      source?.dispose();
    }
  }

  Future<ui.Image> _decode(Uint8List file) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(file);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        final k = min(1.0, 512 / max(w, h));
        return ui.TargetImageSize(
          width: max(1, (w * k).round()),
          height: max(1, (h * k).round()),
        );
      },
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  Future<Uint8List> _draw(ui.Image source, LogoFit f, double side) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final tile = ui.Rect.fromLTWH(0, 0, side, side);
    canvas.drawRect(tile, ui.Paint()..color = ui.Color(f.background));
    final k = side * f.scale / max(f.width, f.height);
    canvas.drawImageRect(
      source,
      ui.Rect.fromLTWH(
        f.left.toDouble(),
        f.top.toDouble(),
        f.width.toDouble(),
        f.height.toDouble(),
      ),
      ui.Rect.fromCenter(
        center: tile.center,
        width: f.width * k,
        height: f.height * k,
      ),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(side.round(), side.round());
    picture.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png!.buffer.asUint8List();
  }

  /// Looks for a logo on the service's own website, then in Google's public
  /// icon cache, and keeps the sharpest. Only the website name is sent. Null
  /// when nothing usable turns up.
  Future<String?> fromWebsite(String domain) async {
    if (kIsWeb) {
      // Browsers may not read other websites, so ours passes the icon on.
      try {
        final r = await http
            .get(Uri.base.resolve('/logo/$domain'))
            .timeout(const Duration(seconds: 8));
        final picture = r.headers['content-type']?.startsWith('image/');
        if (r.statusCode != 200 || picture != true) return null;
        return await _shortSide(r.bodyBytes) < 32
            ? null
            : await fit(r.bodyBytes);
      } catch (e) {
        debugPrint('No logo for $domain: $e');
        return null;
      }
    }
    Uint8List? best;
    var bestSize = 31; // Anything smaller is a blur at this size.
    for (final url in [
      Uri.https('www.$domain', '/apple-touch-icon.png'),
      Uri.https(domain, '/apple-touch-icon.png'),
      for (final host in [domain, 'www.$domain'])
        Uri.https('www.google.com', '/s2/favicons', {
          'domain': host,
          'sz': '128',
        }),
    ]) {
      try {
        final file = await _download(url);
        if (file == null) continue;
        final size = await _shortSide(file);
        if (size > bestSize) (best, bestSize) = (file, size);
        if (bestSize >= 96) break;
      } catch (e) {
        debugPrint('No logo at ${url.host}: $e');
      }
    }
    return best == null ? null : fit(best);
  }

  final _found = <String, Future<String?>>{};

  /// The logo for a well-known service the catalogue has no artwork for.
  Future<String?> forService(Brand b) {
    final running = _found[b.slug];
    if (running != null) return running;
    final search = fromWebsite(b.data);
    _found[b.slug] = search;
    unawaited(
      search.then((logo) {
        // Try again another time: the phone may just be offline.
        if (logo == null) _found.remove(b.slug);
      }),
    );
    return search;
  }

  final _tried = <String>{};

  /// Finds logos for items saved without one. One attempt per item per run.
  Future<void> backfill(
    List<Subscription> items,
    Future<void> Function(String id, String logo) save,
  ) async {
    for (final s in items) {
      if (s.logo != LogoRef.auto) continue;
      final b = index.match(s.name);
      if (b == null || b.kind != BrandKind.web) continue;
      // It has a clear icon already, which suits the big screen better.
      if (Things.instance.find(s.name) != null) continue;
      if (!_tried.add('${s.id} ${b.slug}')) continue;
      final logo = await forService(b);
      if (logo != null) await save(s.id, logo);
    }
  }

  Future<int> _shortSide(Uint8List file) async {
    final image = await _decode(file);
    final side = min(image.width, image.height);
    image.dispose();
    return side;
  }

  static const _maxDownload = 1024 * 1024;

  Future<Uint8List?> _download(Uri url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      return await () async {
        final request = await client.getUrl(url);
        request.headers.set(HttpHeaders.acceptHeader, 'image/png,image/*');
        final response = await request.close();
        final type = response.headers.contentType?.primaryType;
        if (response.statusCode != 200 || type != 'image') return null;
        final out = BytesBuilder(copy: false);
        await for (final chunk in response) {
          out.add(chunk);
          if (out.length > _maxDownload) return null;
        }
        return out.takeBytes();
      }().timeout(const Duration(seconds: 8));
    } finally {
      client.close(force: true);
    }
  }
}
